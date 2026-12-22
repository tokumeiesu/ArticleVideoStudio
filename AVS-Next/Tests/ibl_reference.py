"""Independent quadrature + packed table/region checks; not Rust/Dart/WGSL execution."""
import math, random, re, struct
from pathlib import Path
root=Path(__file__).resolve().parents[1]
raw=bytes.fromhex((root/'Core/avs_core/src/mesh_ibl_lut.hex').read_text())
dart=(root/'Flutter/lib/mesh_ibl_lut.dart').read_text()
assert bytes.fromhex(''.join(re.findall(r"'([0-9a-f]+)'",dart)))==raw
assert len(raw)==64*64*4
entries=[tuple(x/65535 for x in a) for a in struct.iter_unpack('>HH',raw)]
assert all(0<=a<=1 and 0<=b<=1 and a+b<=1.01 for a,b in entries)
# Independent midpoint grid quadrature in half-vector probability coordinates.
def quadrature(nv,r,n=64,m=96):
    a2=r**4; vx=math.sqrt(1-nv*nv); A=B=0
    def g(t):return 2*t/(t+math.sqrt(a2+(1-a2)*t*t))
    gv=g(nv)
    cosines=[math.cos(2*math.pi*(j+.5)/m) for j in range(m)]
    for i in range(n):
        u=(i+.5)/n;hz=math.sqrt((1-u)/(1+(a2-1)*u));s=math.sqrt(1-hz*hz)
        for c in cosines:
            vh=max(0,vx*s*c+nv*hz);nl=2*vh*hz-nv
            if nl<=0:continue
            vis=gv*g(nl)*vh/(nv*hz);fc=(1-vh)**5
            A+=(1-fc)*vis;B+=fc*vis
    return A/(n*m),B/(n*m)
rng=random.Random(91); worst=0
for _ in range(96):
    x=rng.randrange(12,64);y=rng.randrange(17,64);nv=(x+.5)/64;r=(y+.5)/64
    expected=quadrature(nv,r);actual=entries[y*64+x]
    error=max(abs(a-b) for a,b in zip(actual,expected));worst=max(worst,error)
    assert error<.035,(x,y,actual,expected,error)
# Near-mirror, head-on and grazing limiting behavior.
assert entries[63][0]>.99 and entries[63][1]<.0001
assert entries[1][1]>.8
# Cosine-distributed hemisphere integrates linear directional radiance to c+2/3*b*n.
def radical(i):return int(f'{i:032b}'[::-1],2)/2**32
for _ in range(300):
    x,y,z=[rng.gauss(0,1) for _ in range(3)];norm=math.sqrt(x*x+y*y+z*z);x,y,z=x/norm,y/norm,z/norm
    c=2.;b=.8
    samples=[]
    for i in range(128):
        u=(i+.5)/128;phi=2*math.pi*radical(i);samples.append(c+b*(x*math.sqrt(u)*math.cos(phi)+y*math.sqrt(u)*math.sin(phi)+z*math.sqrt(1-u)))
    assert abs(sum(samples)/128-(c+b*z*2/3))<.012
# GGX reflected distribution weighted by NdotL, compare axial first moment to quadrature.
for band in range(1,7):
    a2=(band/6)**4
    def moment(n):
        z=[2*(1-(i+.5)/n)/(1+(a2-1)*(i+.5)/n)-1 for i in range(n)]
        z=[q for q in z if q>0];return sum(q*q for q in z)/sum(z)
    assert abs(moment(64)-moment(65536))<.018
# Atlas rectangles cannot overlap; all bilinear lookups stay in their regions.
regions=[(0,128,128)]+[(128+i*32,64,32) for i in range(6)]+[(320,32,16),(352,64,64)]
assert all(y+h<=416 and w<=128 for y,w,h in regions)
assert all(y+h<=yy for (y,w,h),(yy,ww,hh) in zip(regions,regions[1:]))
for _ in range(2000):
    y,w,h=rng.choice(regions[1:]);u,v=rng.random(),rng.random();x0=math.floor(u*w-.5);y0=math.floor(max(0,min(h-1,v*h-.5)))
    for xx in (x0,x0+1):
        for yy in (y0,min(y0+1,h-1)):
            p=((y+yy)*128+xx%w)*4;assert y<=p//512<y+h and p+3<128*416*4
print(f'[PASS] 4096 packed BRDF entries; 96 independent quadrature comparisons (max error {worst:.5f}); 300 diffuse integrals; 6 GGX bands; 2000 atlas samples')
