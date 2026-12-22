"""Independent topology/rail model, not execution of Dart or Rust."""
from collections import Counter, defaultdict
from random import Random
from math import isclose

def partition_valid(faces, groups):
    if not groups or any(not g or len(g)>64 for g in groups): return False
    if sorted(i for g in groups for i in g)!=list(range(len(faces))): return False
    for g in groups:
        if len(g)==1: continue
        oriented=Counter((a,b) for i in g for a,b in zip(faces[i],faces[i][1:]+faces[i][:1]))
        if any(n!=1 for n in oriented.values()): return False
        border=[(a,b) for a,b in oriented if (b,a) not in oriented]
        if len(border)!=len(g)+2 or len({x for i in g for x in faces[i]})!=len(border): return False
        nxt=dict(border)
        if len(nxt)!=len(border) or set(nxt)!=set(nxt.values()): return False
        start=at=next(iter(nxt)); seen=set()
        while at not in seen: seen.add(at);at=nxt[at]
        if at!=start or len(seen)!=len(border):return False
    return True

def area(v,f):
    a,b,c=(v[i] for i in f);return ((b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]))/2

rng=Random(68)
for _ in range(500):
    n=rng.randrange(2,13);xs=[0.]+sorted(rng.uniform(.01,.99) for _ in range(n-1))+[1.]
    v=[(x,y) for x in xs for y in (0.,1.)]
    faces=[t for i in range(n) for t in ((2*i,2*i+2,2*i+3),(2*i,2*i+3,2*i+1))]
    groups=[[2*i,2*i+1] for i in range(n)]
    assert partition_valid(faces,groups)
    assert not partition_valid(faces,groups[:-1])
    assert not partition_valid(faces,groups+[[0]])
    assert not partition_valid(faces,[[0,1,4,5],*[[j] for j in range(2,len(faces)) if j not in (4,5)]]) if n>=3 else True
    i=rng.randrange(1,n);factor=rng.uniform(-.95,.95);target=i+(-1 if factor<0 else 1)
    out=v[:]
    for j in (0,1):out[2*i+j]=((1-abs(factor))*xs[i]+abs(factor)*xs[target],float(j))
    assert all(area(out,f)>0 for f in faces)
    assert isclose(sum(area(out,f) for f in faces),1.,abs_tol=1e-12)
    assert partition_valid(faces,groups)
    # Vertex slide along a boundary rail retains position between endpoints.
    t=rng.uniform(0,.95);origin=v[0];end=v[2];p=tuple(a+(b-a)*t for a,b in zip(origin,end));assert 0<=p[0]<=end[0] and p[1]==0
print('[PASS] independent 500 strip partitions, rejected incomplete/duplicate/disconnected membership, signed rail slides and area conservation')
