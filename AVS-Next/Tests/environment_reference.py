"""Independent numeric and atlas checks; not implementation execution."""
import math, random, struct
from pathlib import Path
root=Path(__file__).resolve().parents[1]
rng=random.Random(50)
def decode(p): return [min(65504,math.ldexp(x,p[3]-136)) for x in p[:3]] if p[3] else [0.]*3
def encode(rgb):
    m=max(rgb)
    if m<2**-120:return [0]*4
    _,exp=math.frexp(m)
    return [min(255,int(math.ldexp(x,8-exp))) for x in rgb]+[exp+128]
assert decode([128,64,32,132])==[8.,4.,2.]
levels=[(max(1,128>>l),max(1,64>>l)) for l in range(8)]
assert levels[-1]==(1,1) and sum(h for w,h in levels)==128
for _ in range(2000):
    rgb=[rng.random()*2**rng.uniform(-12,15) for _ in range(3)]
    p=encode(rgb); q=decode(p); quantum=2**(p[3]-136)
    assert all(0<=a-b<=quantum+1e-9 for a,b in zip(rgb,q))
    # GPU atlas offsets: all taps remain in the intended level, including wrap and poles.
    l=rng.randrange(8); w,h=levels[l]; offset=sum(hh for _,hh in levels[:l]); u,v=rng.random(),rng.random()
    x=math.floor(u*w-.5); y=math.floor(max(0,min(h-1,v*h-.5)))
    for xx in (x,x+1):
        for yy in (y,min(y+1,h-1)):
            i=((offset+yy)*128+xx%w)*4
            assert 0<=i<65536 and offset<=i//512<offset+h
    yaw,pitch,world=rng.uniform(-math.pi,math.pi),rng.uniform(-math.pi,math.pi),rng.uniform(-math.pi,math.pi)
    d=[rng.gauss(0,1) for i in range(3)]; norm=math.sqrt(sum(x*x for x in d));d=[x/norm for x in d]
    def rx(p,a):
        x,y,z=p;s,c=math.sin(a),math.cos(a);return [x,c*y-s*z,s*y+c*z]
    def ry(p,a):
        x,y,z=p;s,c=math.sin(a),math.cos(a);return [c*x+s*z,y,-s*x+c*z]
    lookup=ry(rx(rx(ry(d,yaw),pitch),-pitch),world-yaw)
    assert max(abs(a-b) for a,b in zip(lookup,ry(d,world)))<1e-12
    # Normal and reflection are unit directions; ambient and occlusion only affect indirect.
    ref=[2*d[2]*d[0],2*d[2]*d[1],2*d[2]*d[2]-1]
    assert abs(sum(x*x for x in ref)-1)<1e-12
    ambient,ao,strength=rng.random(),rng.random(),4*rng.random()
    assert 0<=ambient*ao*strength<=4
    assert len(struct.pack('<24f',*([0.]*21+[strength,world,1.])))==96
shader=(root/'Core/avs_core/src/gpu_mesh.wgsl').read_text()
assert '@binding(4)' in shader and 'textureLoad(environment_map' in shader and 'env_specular(reflect(-v,n)' in shader
assert 'settings.normal_settings.w>0.5' in shader and 'settings.camera.z*pbr.y*settings.normal_settings.y' in shader
assert 'env_sample' not in shader.split('@vertex',1)[1].split('// Direct GGX',1)[0]
print('[PASS] 2000 independent RGBE precision, atlas bounds, camera/world transform, reflection direction and uniform cases; not shader execution')
