"""Independent numeric checks of chart projection/packing and corner remaps; not Dart/Rust execution."""
import math
import numpy as np
from collections import defaultdict
v=np.array([[-1,-1,-1],[1,-1,-1],[1,-1,1],[-1,-1,1],[-1,1,-1],[1,1,-1],[1,1,1],[-1,1,1]],float)
f=np.array([[0,1,2],[0,2,3],[4,7,6],[4,6,5],[0,4,5],[0,5,1],[1,5,6],[1,6,2],[2,6,7],[2,7,3],[3,7,4],[3,4,0]])
def project(vertices,faces):
    p=vertices[faces];n=np.cross(p[0,1]-p[0,0],p[0,2]-p[0,0]);n/=np.linalg.norm(n);u=p[0,1]-p[0,0];u/=np.linalg.norm(u);w=np.cross(n,u)
    return (p-p[0,0])@np.stack([u,w],axis=1)
def pack(groups,pad=.04):
    cols=math.ceil(math.sqrt(len(groups)));rows=math.ceil(len(groups)/cols);cell=1/max(cols,rows)
    lo=[a.min(axis=0) for a in groups];sizes=[a.max(axis=0)-l for a,l in zip(groups,lo)];s=cell*(1-2*pad)/max(x.max() for x in sizes)
    return [(a-l)*s+np.array([i%cols,i//cols])*cell+(cell-b*s)/2 for i,(a,l,b) in enumerate(zip(groups,lo,sizes))]
# Expected cube chart pairs derived from known cube faces (not app union-find).
groups=[project(v,f[i:i+2]).reshape(-1,2) for i in range(0,12,2)];uv=np.concatenate(pack(groups))
assert uv.shape==(36,2) and (uv>0).all() and (uv<1).all()
assert np.array_equal(uv[0],uv[3]);assert not np.array_equal(uv[0],uv[12])
# Check all chart boxes are disjoint.
boxes=[(a.min(0),a.max(0)) for a in np.split(uv,6)]
for i,(lo,hi) in enumerate(boxes):
    for a,b in boxes[i+1:]:assert np.any(hi<a) or np.any(b<lo)
rng=np.random.default_rng(43)
for _ in range(2000):
    # UV centroid subdivision partitions signed area; reversing winding changes sign.
    a,b,c=rng.uniform(-10,10,(3,2));m=(a+b+c)/3
    def area(a,b,c):
        u=b-a;w=c-a;return u[0]*w[1]-u[1]*w[0]
    assert np.isclose(area(a,b,c),area(a,b,m)+area(b,c,m)+area(c,a,m))
    assert np.isclose(area(a,b,c),-area(a,c,b))
    # Packing independent rectangles uses one scale and separate cells.
    charts=[rng.uniform(-5,5,(3,2)) for j in range(1+int(rng.integers(1,12)))];out=pack(charts)
    assert all((g>0).all() and (g<1).all() for g in out)
    boxes=[(g.min(0),g.max(0)) for g in out]
    for i,(lo,hi) in enumerate(boxes):
        for a,b in boxes[i+1:]:assert np.any(hi<a) or np.any(b<lo)
print('[PASS] 6 cube charts, per-corner seam fixture and 2000 independent subdivision/packing cases')
