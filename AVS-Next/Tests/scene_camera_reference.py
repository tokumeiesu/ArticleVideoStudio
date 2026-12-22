"""Independent legacy camera-ray / GPU projection reference; not a Rust/GPU execution."""
import math,random
rng=random.Random(187)
W,H=960,540
# The old StudioModelingRender452 ray uses u*tan(fov/2), v*tan(fov/2)/aspect.
# Forward-projection must invert that ray; reverse depth must remain in [0,1].
for i in range(5000):
    n=rng.uniform(.01,10); f=n+rng.uniform(.1,9000)
    d=rng.uniform(n,f); fov=rng.uniform(5,150); scale=rng.uniform(.1,1000)
    u,v=rng.uniform(-1,1),rng.uniform(-1,1)
    aspect=W/H
    if i%2:
        tx=math.tan(math.radians(fov)/2);x=u*tx*d;y=v*tx*d/aspect
        clip=(x/tx,y/tx*aspect,n*(f-d)/(f-n),d)
    else:
        x=u*scale/2;y=v*scale/2/aspect
        clip=(x*2/scale,y*2/scale*aspect,(f-d)/(f-n),1)
    assert abs(clip[0]/clip[3]-u)<1e-10 and abs(clip[1]/clip[3]-v)<1e-10
    assert 0<=clip[2]/clip[3]<=1
    def z(d):return (n*(f-d)/(f-n)/d) if i%2 else ((f-d)/(f-n))
    assert abs(z(n)-1)<1e-9 and abs(z(f))<1e-9 and z(n/2)>1 and z(f+1)<0
    assert z(d)>=z((d+f)/2)
# Default pose looks toward world origin in Blender axes, local camera -Z.
a=math.atan2(6,3);y=math.cos(a)*6+math.sin(a)*(-3);z=-math.sin(a)*6+math.cos(a)*(-3)
assert abs(y)<1e-10 and abs(z+math.sqrt(45))<1e-10
print('[PASS] 5000 legacy camera projection/reverse-depth reference cases (Python only)')
