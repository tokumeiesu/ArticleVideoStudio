"""Independent image/ORM reference arithmetic and metadata contract; not Dart execution."""
import math, random, json, pathlib
rng=random.Random(54)

def linear(c):
    x=c/255
    return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4

def srgb(v):
    return math.floor(255*(12.92*v if v<=.0031308 else 1.055*v**(1/2.4)-.055)+.5)

def sample(image,u,v):
    return image[min(len(image)-1,max(0,math.floor((1-v)*len(image))))][min(len(image[0])-1,max(0,math.floor(u*len(image[0]))))]

for _ in range(2000):
    w,h=rng.randrange(1,12),rng.randrange(1,12)
    image=[[tuple(rng.randrange(256) for _ in range(3)) for _ in range(w)] for _ in range(h)]
    x,y=rng.randrange(w),rng.randrange(h)
    u,v=(x+.5)/w,1-(y+.5)/h
    pixel=sample(image,u,v);assert pixel==image[y][x]
    assert tuple(srgb(linear(c)) for c in pixel)==pixel
    data=sum(pixel)/765
    assert 0<=data<=1 and abs(data-sum(c/255 for c in pixel)/3)<1e-15
    old=tuple(rng.randrange(256) for _ in range(3))
    metal,rough=rng.random(),rng.random();flags=rng.choice([(True,False),(False,True),(True,True)])
    packed=(old[0],math.floor(rough*255+.5) if flags[1] else old[1],math.floor(metal*255+.5) if flags[0] else old[2])
    assert packed[0]==old[0]
    for i,flag,value in [(1,flags[1],rough),(2,flags[0],metal)]:
        # The applied material factor must be 1 for spatial channels; retained channels still multiply by the scalar.
        scalar=1 if flag else value
        expected=value if flag else old[i]/255*value
        assert abs(packed[i]/255*scalar-expected)<=.5/255+1e-15
    assert json.loads(json.dumps({'width':w,'height':h,'rgb_hex':bytes(c for row in image for p in row for c in p).hex()}))['rgb_hex']==bytes(c for row in image for p in row for c in p).hex()
for c in range(256):assert srgb(linear(c))==c
root=pathlib.Path(__file__).resolve().parents[1]
graph=(root/'Flutter/lib/mesh_shader_graph.dart').read_text();editor=(root/'Flutter/lib/mesh_editor.dart').read_text();rust=(root/'Core/avs_core/src/mesh_shader_graph.rs').read_text()
assert all(k in graph for k in ('image_texture','image_value','sample(coord).map(linear)','/765.0','bytes[prior[0]]','rough?quantize','metal?quantize','maxImageNodes=4'))
assert all(k in editor for k in ('graph.spatialMetallic?1.0','graph.spatialRoughness?1.0','graphPixels+maps.fold','compute(bakeShaderGraphWorker'))
assert all(k in rust for k in ('image_pixels','self.outputs[3..]','self.outputs[1..3]','t.width>256','t.height>256'))
print('[PASS] 2000 independent image/UV/color/data/ORM factor cases; 256 sRGB roundtrips; static dual-schema connections')
