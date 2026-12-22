"""Independent numerical reference, not shader execution."""
import random, math, struct
from math import pi

def linear(x):return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4
def srgb(x):
    x=max(0,min(1,x));return 12.92*x if x<=.0031308 else 1.055*x**(1/2.4)-.055
def unit(x):
    m=math.hypot(*x);return tuple(v/m for v in x) if m>1e-12 else (0,0,1)
def shade(base,n,l,rough,metal,ao,amb,em):
    dot=lambda a,b:sum(x*y for x,y in zip(a,b))
    v=(0,0,1);h=unit((l[0],l[1],l[2]+1));nl=max(0,dot(n,l));nv=max(0,dot(n,v));nh=min(1,max(0,dot(n,h)));vh=min(1,max(0,dot(v,h)))
    r=max(.045,rough);a2=r**4;d=a2/max(pi*((1-nh*nh)+nh*nh*a2)**2,1e-12);k=(r+1)**2/8
    g=lambda x:x/(x*(1-k)+k)
    result=[]
    for c in base:
        f0=.04*(1-metal)+c*metal;f=f0+(1-f0)*(1-vh)**5
        direct=((1-f)*(1-metal)*c/pi+d*g(nl)*g(nv)/max(4*nl*nv,1e-6)*f)*nl*(1-amb)*pi if nl>0 and nv>0 else 0
        result.append(direct+amb*ao*c*(1-metal)+c*em)
    return result
rng=random.Random(48)
for i in range(2000):
    n=unit([rng.uniform(-1,1) for _ in range(3)]);l=unit([rng.uniform(-1,1) for _ in range(3)])
    b=[linear(rng.random())*linear(rng.random()) for _ in range(3)];r,m,a,e=[rng.random() for _ in range(4)]
    lo=shade(b,n,l,r,m,0,a,e);hi=shade(b,n,l,r,m,1,a,e)
    assert all(math.isfinite(x) and 0<=x for x in lo+hi)
    assert all(abs(y-x-a*c*(1-m))<1e-10 for x,y,c in zip(lo,hi,b))
    assert shade(b,n,l,r,m,0,0,e)==shade(b,n,l,r,m,1,0,e)
    assert all(0<=round(255*srgb(x))<=255 for x in hi)
    data=struct.pack('<37f',*([0.]*31+[m,a,1.]+[1.,1.5,0.]));assert len(data)==148
    assert all(abs(x-y)<1e-7 for x,y in zip(struct.unpack_from('<3f',data,124),(m,a,1)))
for x in range(256):assert round(srgb(linear(x/255))*255)==x
b=[.2,.4,.8];n=l=(0,0,1)
assert shade(b,n,l,.5,0,1,1,0)==b
assert shade(b,n,l,0,1,1,1,0)==[0,0,0]
# normal incidence dielectric, r=.5: D=16/pi, G=1, F=.04 => diffuse .96*c and spec .16
assert all(abs(x-(.96*c+.16))<1e-12 for x,c in zip(shade(b,n,l,.5,0,1,0,0),b))
print('PASS: 2000 independent PBR/AO and instance-layout cases; 256 sRGB roundtrips; analytic normal incidence')
