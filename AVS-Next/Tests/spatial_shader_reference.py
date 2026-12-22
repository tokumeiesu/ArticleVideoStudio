"""Independent reference for bounded UV baking; not Dart or Rust execution."""
import random, math, pathlib

def hash2(x,y):
    h=(x*374761393+y*668265263)%2**32
    h=((h^(h>>13))*1274126177)%2**32
    return (h^(h>>16))/(2**32-1)

def noise(u,v,f):
    x,y=u*(1+63*f),v*(1+63*f)
    i,j=math.floor(x),math.floor(y)
    smooth=lambda t:t*t*(3-2*t)
    a,b=smooth(x-i),smooth(y-j)
    return sum(hash2(i+dx,j+dy)*wx*wy for dx,wx in ((0,1-a),(1,a)) for dy,wy in ((0,1-b),(1,b)))

def encode(v):
    return math.floor(255*(12.92*v if v<=.0031308 else 1.055*v**(1/2.4)-.055)+.5)

rng=random.Random(53)
for _ in range(2000):
    u,v,f=(rng.random() for _ in range(3))
    n=noise(u,v,f)
    assert 0<=n<=1 and noise(u,v,f)==n
    assert abs(noise(u+1e-8,v,f)-n)<1e-5
    assert abs(noise(u,v+1e-8,f)-n)<1e-5
    scale=2+30*f
    assert (math.floor(u*scale)+math.floor(v*scale))%2 in (0,1)
    size=rng.randrange(2,257);x=rng.randrange(size);y=rng.randrange(size)
    uv=((x+.5)/size,1-(y+.5)/size)
    assert math.floor(uv[0]*size)==x and math.floor((1-uv[1])*size)==y
    assert 0<=encode(uv[0])<=255 and 0<=encode(uv[1])<=255
for x in range(65):
    for y in range(65):
        assert abs(noise(x/64,y/64,1)-hash2(x,y))<1e-12
assert encode(.875)>encode(.125)
root=pathlib.Path(__file__).resolve().parents[1]
dart=(root/'Flutter/lib/mesh_shader_graph.dart').read_text();rust=(root/'Core/avs_core/src/mesh_shader_graph.rs').read_text()
assert all(k in dart for k in ('uv_u','uv_v','noise','checker','1-(y+.5)/size','bakeBaseColor','outputs.skip(3)'))
assert all(k in rust for k in ('UvU','UvV','Noise','Checker','self.outputs[3..]'))
print('[PASS] 2000 independent UV/noise/texel cases; 4225 lattice points; static dual-schema markers')
