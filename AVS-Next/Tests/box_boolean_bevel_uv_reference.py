#!/usr/bin/env python3
"""Independent reference calculation, not execution of Dart/Rust implementation."""
import itertools as it, random, math
from collections import Counter, defaultdict
import numpy as np
rng=random.Random(62)
checked=0
for trial in range(200):
    lo=np.array([-rng.uniform(.7,1.4) for _ in range(3)])
    hi=np.array([rng.uniform(.7,1.4) for _ in range(3)])
    half=rng.randint(1,8)*.25;center=(lo+hi)/2;center[trial%3]+=rng.uniform(-1.8,1.8)
    low=center-half;high=center+half
    if np.any(low < -4) or np.any(high > 4): continue
    q=[sorted(set([lo[a],hi[a],low[a],high[a]])) for a in range(3)]
    if any(min(np.diff(x))<.002 for x in q):continue
    cells=list(it.product(*(range(len(x)-1) for x in q)))
    def cell_inside(p,l,h):return all(q[a][p[a]]>=l[a] and q[a][p[a]+1]<=h[a] for a in range(3))
    a={p for p in cells if cell_inside(p,lo,hi)};b={p for p in cells if cell_inside(p,low,high)}
    overlap=np.prod(np.maximum(0,np.minimum(hi,high)-np.maximum(lo,low)))
    va=np.prod(hi-lo);vb=(2*half)**3
    for occupied,expected in [(a|b,va+vb-overlap),(a-b,va-overlap),(a&b,overlap)]:
        if not occupied:assert abs(expected)<1e-10;continue
        tris=[];edges=Counter();directions=Counter();links=defaultdict(list)
        for p in occupied:
            for ax,sign in it.product(range(3),[-1,1]):
                t=list(p);t[ax]+=sign
                if tuple(t) in occupied:continue
                u,w=(ax+1)%3,(ax+2)%3;corners=[]
                for du,dw in [(0,0),(1,0),(1,1),(0,1)]:
                    k=list(p);k[ax]+=sign>0;k[u]+=du;k[w]+=dw;corners.append(tuple(k))
                if sign<0:corners.reverse()
                tris += [(corners[0],corners[1],corners[2]),(corners[0],corners[2],corners[3])]
        volume=0.
        for face in tris:
            pts=[np.array([q[a][p[a]] for a in range(3)]) for p in face]
            volume+=np.dot(pts[0],np.cross(pts[1],pts[2]))/6
            for i in range(3):
                x,y,z=face[i],face[(i+1)%3],face[(i+2)%3];key=tuple(sorted((x,y)));edges[key]+=1;directions[key]+=1 if x<y else -1;links[x].append((y,z))
        assert math.isclose(volume,expected,rel_tol=1e-10,abs_tol=1e-10)
        assert set(edges.values())=={2} and set(directions.values())=={0}
        for link in links.values():
            seen={link[0][0]}
            while True:
                new=seen|{b for a,b in link if a in seen}|{a for a,b in link if b in seen}
                if new==seen:break
                seen=new
            assert all(a in seen and b in seen for a,b in link)
        checked+=1
# Independent affine projection identity for random side charts and positions.
for i in range(2000):
    origin=np.array([rng.uniform(-2,2),rng.uniform(-2,2)])
    u=np.array([rng.random(),rng.random()]);v=np.array([rng.random(),rng.random()]);x,y=rng.random(),rng.random()
    corners=[origin,origin+u,origin+v,origin+u+v]
    interp=corners[0]+x*(corners[1]-corners[0])+y*(corners[2]-corners[0])
    expected=(1-x)*(1-y)*corners[0]+x*(1-y)*corners[1]+(1-x)*y*corners[2]+x*y*corners[3]
    assert np.allclose(interp,expected,atol=1e-12)
print(f'[PASS] {checked} nonempty box boolean reference results: volume, edge incidence, vertex links; 2000 affine UV cases')
