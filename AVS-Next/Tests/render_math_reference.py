#!/usr/bin/env python3
"""Independent reference geometry checks; does NOT execute Rust/Dart."""
import math,random
D=16.;F=92.*D
rng=random.Random(37)
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
assert math.sqrt(3)*6<D
for i in range(1000):
    points=[tuple(rng.uniform(-6,6) for _ in range(3)) for _ in range(3)]
    p=[(F*x/(D-z),F*y/(D-z),1/(D-z)) for x,y,z in points]
    weights=[rng.random() for _ in range(3)];weights=[w/sum(weights) for w in weights]
    x,y,recip=[sum(w*a[j] for w,a in zip(weights,p)) for j in range(3)]
    n=cross(sub(points[1],points[0]),sub(points[2],points[0]));eye=(0,0,D);ray=(x/F,y/F,-1)
    den=dot(n,ray)
    assert abs(den)>1e-10
    t=dot(n,sub(points[0],eye))/den
    assert t>0 and math.isclose(recip,1/t,rel_tol=1e-9,abs_tol=1e-10)
print('[PASS] 1000 independent perspective reciprocal-depth / ray-plane comparisons')
for yaw in range(-180,181,15):
    for pitch in range(-90,91,15):
        a,b=math.radians(yaw),math.radians(pitch);v=(math.sin(a)*math.cos(b),math.sin(b),math.cos(a)*math.cos(b))
        assert math.isclose(dot(v,v),1,abs_tol=1e-12)
print('[PASS] 325 independent direction-light unit length comparisons')
