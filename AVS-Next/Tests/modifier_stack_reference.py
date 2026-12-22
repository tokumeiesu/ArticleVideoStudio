#!/usr/bin/env python3
"""Independent geometry invariants; not execution of Flutter/Rust."""
import random, math
from collections import Counter

def cross2(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def midpoint(a,b):return tuple((x+y)*.5 for x,y in zip(a,b))
def split(v,f,uv,slots):
    out=list(v);edges={};faces=[];corners=[];materials=[]
    for face,u,slot in zip(f,uv,slots):
        a,b,c=face
        def index(i,j):
            key=tuple(sorted((i,j)))
            if key not in edges:edges[key]=len(out);out.append(midpoint(v[i],v[j]))
            return edges[key]
        ab,bc,ca=index(a,b),index(b,c),index(c,a)
        faces.extend(((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)))
        x,y,z=u;xy,yz,zx=midpoint(x,y),midpoint(y,z),midpoint(z,x)
        corners.extend(((x,xy,zx),(xy,y,yz),(zx,yz,z),(xy,yz,zx)));materials.extend([slot]*4)
    return out,faces,corners,materials
r=random.Random(59)
for _ in range(2000):
    a,b=r.uniform(.02,1),r.uniform(.02,1)
    v=[(0,0),(a,0),(0,b),(-a,0)];f=[(0,1,2),(0,2,3)]
    # Different UV values across the seam: geometry is shared but corner values are not.
    uv=[((0,0),(1,0),(0,1)),((.5,0),(.5,1),(1,0))];slots=[1,2]
    out,faces,corners,materials=split(v,f,uv,slots)
    assert len(out)==9 and len(faces)==8 and len(corners)==8 and Counter(materials)=={1:4,2:4}
    assert all(math.isclose(cross2(*(out[i] for i in t)),a*b/4,abs_tol=1e-12) for t in faces)
    assert corners[0][2]==(0,.5) and corners[4][1]==(.5,.5)
    assert sum(1 for p in out if p==(0,b/2))==1
    offset=r.uniform(1.5,2.5)
    copied=[(x+offset,y) for x,y in v]
    assert all(math.isclose(cross2(*(copied[i] for i in t)),a*b,abs_tol=1e-12) for t in f)
    assert cross2(v[0],v[2],v[3])==cross2(v[0],v[1],v[2])
print('[PASS] topology reference: 2000 shared-edge, UV seam, winding, face material and array translation cases')
