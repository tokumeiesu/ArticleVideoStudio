#!/usr/bin/env python3
"""Independent geometric reference, not Rust/Dart execution."""
import math, random, struct
from collections import Counter
import numpy as np
rng=random.Random(61)
for _ in range(200):
    lo=np.array([rng.uniform(-3,-1) for _ in range(3)])
    hi=np.array([rng.uniform(1,3) for _ in range(3)])
    width=rng.uniform(.01,.9)
    sign=lambda c,a: 1 if c&(1<<a) else -1
    v=np.array([[hi[k]-(0 if k==a else width) if sign(c,k)>0 else lo[k]+(0 if k==a else width) for k in range(3)] for c in range(8) for a in range(3)])
    f=[]
    def poly(ids,n):
        n=np.array(n,dtype=float); n/=np.linalg.norm(n)
        u=np.cross(n,[1,0,0] if abs(n[0])<.8 else [0,1,0]);u/=np.linalg.norm(u);w=np.cross(n,u)
        p=v[ids]-v[ids].mean(axis=0);ids=[ids[i] for i in np.argsort(np.arctan2(p@w,p@u))];i=ids.index(min(ids));ids=ids[i:]+ids[:i]
        f.extend((ids[0],ids[i],ids[i+1]) for i in range(1,len(ids)-1))
    for a in range(3):
        for s in [-1,1]:
            n=np.zeros(3);n[a]=s;poly([3*c+a for c in range(8) if sign(c,a)==s],n)
    for a in range(3):
        for b in range(a+1,3):
            for sa in [-1,1]:
                for sb in [-1,1]:
                    n=np.zeros(3);n[a]=sa;n[b]=sb;poly([i for c in range(8) if sign(c,a)==sa and sign(c,b)==sb for i in (3*c+a,3*c+b)],n)
    for c in range(8):poly([3*c+i for i in range(3)],[sign(c,a) for a in range(3)])
    assert len(v)==24 and len(f)==44
    directed=Counter((t[j],t[(j+1)%3]) for t in f for j in range(3));assert all(n==1 and directed[b,a]==1 for (a,b),n in directed.items())
    center=(lo+hi)*.5
    assert all(np.dot(np.cross(v[b]-v[a],v[c]-v[a]),v[a]-center)>0 for a,b,c in f)
    # Chamfer cuts away 12 edge wedges and restores overlaps at 8 corners.
    volume=sum(np.dot(v[a]-center,np.cross(v[b]-center,v[c]-center))/6 for a,b,c in f)
    L=hi-lo; expected=np.prod(L)-2*width**2*sum(L)+16/3*width**3
    assert math.isclose(volume,expected,rel_tol=1e-10), (volume,expected)
# Realistic dense grid: 4096 vertices, 7938 faces; UV seams may create 24576 vertices on export, uint16 safe.
v=[(x/63,y/63,0.) for y in range(64) for x in range(64)]
f=[t for y in range(63) for x in range(63) for a in [y*64+x] for t in [(a,a+1,a+65),(a,a+65,a+64)]]
assert len(v)==4096 and len(f)==7938 and max(max(t) for t in f)==4095
assert len(struct.pack('<'+'H'*(8192*3),*range(8192*3)))==49152
assert 8192*148==1212416 and 8192*3<65536
print('[PASS] 200 box chamfer reference cases: manifold, winding, volume; dense grid and uint16 bound (not compiled implementation)')
