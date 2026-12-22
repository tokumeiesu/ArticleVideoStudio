"""Independent numeric reference for one-shot two-bone IK (not native/Dart execution)."""
import math
import random
import numpy as np
from scipy.spatial.transform import Rotation
R=random.Random(9901)
def vec():return np.array([R.uniform(-1,1) for _ in range(3)])
def unit(v):return v/np.linalg.norm(v)
def perpendicular(v):return unit(np.cross(v,[1,0,0] if abs(v[0])<.8 else [0,1,0]))
def rot(angles):return Rotation.from_euler('YXZ', [angles[1],angles[0],angles[2]],degrees=True).as_matrix()
def extract(m):
    cp=math.hypot(m[0,2],m[2,2]);x=math.atan2(-m[1,2],cp)
    y=math.atan2(m[0,2],m[2,2]) if cp>1e-7 else math.atan2(-m[2,0],m[0,0]);z=math.atan2(m[1,0],m[1,1]) if cp>1e-7 else 0
    angles=np.degrees([x,y,z]);assert np.max(abs(rot(angles)-m))<1e-6;return angles
def swing(basis,old,new):
    a,b=unit(old),unit(new);c=np.clip(a@b,-1,1);cross=np.cross(a,b);s=np.linalg.norm(cross)
    if s<=1e-9 and c>=0:return basis
    axis=perpendicular(a) if s<=1e-9 else cross/s;angle=math.atan2(s,c)
    # Rodrigues column formula compared with independent SciPy quaternion.
    co,si=math.cos(angle),math.sin(angle)
    got=np.column_stack([v*co+np.cross(axis,v)*si+axis*(axis@v)*(1-co) for v in basis.T])
    assert np.max(abs(got-Rotation.from_rotvec(axis*angle).as_matrix()@basis))<1e-10
    return got
def targets(root,upper,lower,target,pole,lo,hi):
    a,b=np.linalg.norm(upper),np.linalg.norm(lower);delta=target-root;wanted=np.linalg.norm(delta)
    direction=unit(delta) if wanted>1e-9 else unit(upper+lower) if np.linalg.norm(upper+lower)>1e-9 else unit(upper)
    flex=np.clip(math.acos(np.clip((wanted*wanted-a*a-b*b)/(2*a*b),-1,1)),math.radians(lo),math.radians(hi))
    along=a+b*math.cos(flex);height=b*math.sin(flex);distance=math.hypot(along,height);x=np.clip(a*along/distance if distance>1e-9 else 0,-a,a);y=math.sqrt(max(0,a*a-x*x))
    guide=upper if pole is None else pole-root;perp=guide-direction*(guide@direction)
    if np.linalg.norm(perp)<=1e-9:
        if pole is not None and y>(a+b)*1e-6:raise ValueError('ambiguous pole')
        bend=perpendicular(direction)
    else:bend=unit(perp)
    m=root+direction*x+bend*y;e=root+direction*distance
    # Independent cosine distance, triangle lengths and flexion checks.
    expected=math.sqrt(max(0,a*a+b*b+2*a*b*math.cos(flex)))
    assert abs(np.linalg.norm(e-root)-expected)<1e-7
    assert abs(np.linalg.norm(m-root)-a)<1e-7 and abs(np.linalg.norm(e-m)-b)<1e-7
    assert abs(math.acos(np.clip(unit(m-root)@unit(e-m),-1,1))-flex)<1e-6
    return m,e
for i in range(1000):
    root=vec();p=rot([R.uniform(-180,180) for _ in range(3)]);r=p@rot([R.uniform(-180,180) for _ in range(3)]);m=r@rot([R.uniform(-180,180) for _ in range(3)])
    u=vec();v=vec();upper=r@u;lower=m@v;target=root+vec()*R.uniform(0,4);pole=root+vec();lo=R.uniform(0,90);hi=R.uniform(lo,180)
    wm,we=targets(root,upper,lower,target,pole,lo,hi)
    nr=swing(r,upper,wm-root);rr=p@rot(extract(p.T@nr));nm=rr@(r.T@m);am=root+rr@u
    nm=swing(nm,nm@v,we-am);mm=rr@rot(extract(rr.T@nm));ae=am+mm@v
    assert np.linalg.norm(am-wm)<1e-6 and np.linalg.norm(ae-we)<1e-6
    # Independently verify residual is nearest point on allowed radial interval.
    a,b=np.linalg.norm(u),np.linalg.norm(v);dist=lambda f:math.sqrt(max(0,a*a+b*b+2*a*b*math.cos(math.radians(f))))
    wanted=np.linalg.norm(target-root);expected=abs(wanted-np.clip(wanted,dist(hi),dist(lo)))
    assert abs(np.linalg.norm(ae-target)-expected)<1e-6
for x in [-90,90]:
    for _ in range(100):extract(rot([x,R.uniform(-180,180),R.uniform(-180,180)]))
for a,b,target,lo,hi in [(1,1,[0,0,0],0,180),(1,1,[3,0,0],0,180),(1,2,[0,0,0],0,180),(1,1,[3,0,0],60,120),(1,1,[-2,0,0],0,180)]:
    targets(np.zeros(3),np.array([a,0,0]),np.array([b,0,0]),np.array(target),None,lo,hi)
try:targets(np.zeros(3),np.array([1,0,0]),np.array([1,0,0]),np.array([1,0,0]),np.array([2,0,0]),0,180)
except ValueError:pass
else:raise AssertionError('ambiguous pole accepted')
print('[PASS] 1000 random chains, 200 gimbal-lock conversions, 5 singular/clamped cases and ambiguous pole rejection')
