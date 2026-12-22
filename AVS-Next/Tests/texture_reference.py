"""Independent numerical/format reference, not Rust/WGSL execution."""
import math,random,struct
rng=random.Random(44)
# Known top-left to bottom-right, V upwards and edge clamp.
pixels=bytes.fromhex('ff000000ff000000ffffffff')
def sample(uv,w,h,data):
    x=min(w-1,max(0,math.floor(uv[0]*w)));y=min(h-1,max(0,math.floor((1-uv[1])*h)))
    return tuple(data[(y*w+x)*3:(y*w+x+1)*3])
assert [sample(uv,2,2,pixels) for uv in [(0,1),(1,1),(0,0),(1,0),(-100,100),(100,-100)]]==[(255,0,0),(0,255,0),(0,0,255),(255,255,255),(255,0,0),(255,255,255)]
for _ in range(2000):
    # Generate model-space barycentric coordinates, then project to screen weights.
    weights=[rng.random() for _ in range(3)];weights=[w/sum(weights) for w in weights]
    z=[rng.uniform(-10,10) for _ in range(3)];q=[1/(16-d) for d in z]
    uv=[(rng.uniform(-100,100),rng.uniform(-100,100)) for _ in range(3)]
    screen=[w/r for w,r in zip(weights,q)];screen=[s/sum(screen) for s in screen]
    denom=sum(s*r for s,r in zip(screen,q))
    got=[sum(s*r*t[k] for s,r,t in zip(screen,q,uv))/denom for k in (0,1)]
    want=[sum(w*t[k] for w,t in zip(weights,uv)) for k in (0,1)]
    assert max(abs(x-y) for x,y in zip(got,want))<1e-10
    rgb=[rng.randrange(256) for _ in range(3)];tex=[rng.randrange(256) for _ in range(3)]
    assert [(a*b+127)//255 for a,b in zip(rgb,tex)]==[math.floor(a*b/255+.5) for a,b in zip(rgb,tex)]
    packed=struct.pack('<37f',*([0.]*25+[x for pair in uv for x in pair]+[0.,1.,0.]+[1.,1.5,0.]));assert len(packed)==148
    assert all(abs(a-b)<1e-5 for a,b in zip(struct.unpack_from('<6f',packed,100),[x for pair in uv for x in pair]+[0.,1.,0.]))
print('[PASS] UV orientation/clamp, 2000 independent perspective correction, tint rounding and 148-byte instance layouts (not implementation execution)')
