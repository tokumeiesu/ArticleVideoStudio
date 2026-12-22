#!/usr/bin/env python3
"""Independent geometry reference (not Dart/Rust execution)."""
import math,random

def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def reference(v,f,hs,strength,mid):
    n=[[0.]*3 for _ in v];height=[0.]*len(v);w=height.copy()
    for i,(a,b,c) in enumerate(f):
        q=cross(sub(v[b],v[a]),sub(v[c],v[a]));area=math.sqrt(dot(q,q))
        for j,k in enumerate((a,b,c)):
            for t in range(3):n[k][t]+=q[t]
            height[k]+=area*hs[3*i+j];w[k]+=area
    out=[]
    for i,p in enumerate(v):
        if w[i]==0:out.append(p);continue
        l=math.sqrt(dot(n[i],n[i]));assert l>1e-6
        out.append(tuple(x+y/l*(height[i]/w[i]-mid)*strength for x,y in zip(p,n[i])))
    return out
r=random.Random(58)
for _ in range(2000):
    a,b=r.uniform(.1,1),r.uniform(.1,1);v=[(0,0,0),(a,0,0),(0,b,0),(-2*a,0,0),(0,0,3)]
    f=[(0,1,2),(0,2,3)];hs=[r.random() for _ in range(6)];s=r.uniform(-2,2);m=r.random()
    out=reference(v,f,hs,s,m)
    expected=[(hs[0]+2*hs[3])/3,hs[1],(hs[2]+2*hs[4])/3,hs[5]]
    for i,h in enumerate(expected):
        assert out[i][:2]==v[i][:2] and abs(out[i][2]-(h-m)*s)<1e-12
    assert out[4]==v[4]
    assert reference(v,f,hs,0,m)==v
print('[PASS] displacement independent planar reference: 2000 cases, shared-corner weighting and loose vertices')
