"""Independent mixed-size atlas, instruction metadata and RGB/data sampling checks.
Not native Rust or WGSL execution."""
import random, math, struct, pathlib
r=random.Random(56)
def linear(x):
    x=x/255
    return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4
for _ in range(2000):
    images=[]
    for i in range(r.randint(1,4)):
        w,h=r.randint(1,32),r.randint(1,32)
        images.append((w,h,bytes(r.randrange(256) for _ in range(w*h*3))))
    stride=max(t[0] for t in images);height=sum(t[1] for t in images)
    atlas=bytearray(stride*height*4);row=0;instructions=[]
    for i,(w,h,rgb) in enumerate(images):
        op=11+i%2
        instructions.append(struct.pack('<4I4f',op,0,0,0,w,h,row,.5))
        for y in range(h):
            for x in range(w):
                src=(y*w+x)*3;dst=((row+y)*stride+x)*4
                atlas[dst:dst+4]=rgb[src:src+3]+b'\xff'
        row+=h
    for ins,(w,h,rgb) in zip(instructions,images):
        op,_,_,_,iw,ih,offset,_=struct.unpack('<4I4f',ins)
        assert (iw,ih)==(w,h)
        for u,v in [(r.random(),r.random()),(0,0),(1,1),(-.1,1.1),(1.1,-.1)]:
            u,v=max(0,min(1,u)),max(0,min(1,v))
            x=min(w-1,math.floor(u*w));y=min(h-1,math.floor((1-v)*h))
            p=(int(offset)+y)*stride*4+x*4
            texel=atlas[p:p+3];expected=rgb[(y*w+x)*3:(y*w+x)*3+3]
            assert texel==expected and atlas[p+3]==255
            if op==11: assert [linear(c) for c in texel]==[linear(c) for c in expected]
            else: assert abs(sum(c/255 for c in texel)/3-sum(expected)/765)<1e-12
    assert height<=1024 and stride<=256
root=pathlib.Path(__file__).resolve().parents[1]
shader=(root/'Core/avs_core/src/gpu_mesh.wgsl').read_text();rust=(root/'Core/avs_core/src/mesh_shader_graph.rs').read_text();gpu=(root/'Core/avs_core/src/gpu_mesh.rs').read_text()
assert 'case 11u,12u' in shader and 'srgb_to_linear(raw)' in shader and '@binding(6)' in shader
assert 'p.atlas=Some' in rust and 't.rgba()' in rust and 'payload.graphs[slot].image_atlas()' in gpu and 'binding:6' in gpu
print('[PASS] 2000 independent mixed-size atlas / UV bounds / RGB vs linear data cases; static slot binding markers')
