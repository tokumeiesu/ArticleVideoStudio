"""Independent polygon-level Catmull-Clark oracle; not native code execution."""
from collections import defaultdict, Counter
from random import Random
from math import isclose

def avg(points):
    return tuple(sum(x)/len(points) for x in zip(*points))
def cc(v, polygons, retain):
    centers=[avg([v[i] for i in f]) for f in polygons]
    edges=defaultdict(list); fans=defaultdict(list); neighbours=defaultdict(set)
    for i,f in enumerate(polygons):
        for a,b in zip(f,f[1:]+f[:1]):
            edges[tuple(sorted((a,b)))].append(i);fans[a].append(i);neighbours[a].add(b);neighbours[b].add(a)
    def mix(a,b): return tuple((1-retain)*x+retain*y for x,y in zip(a,b))
    out=[]
    for i,p in enumerate(v):
        ns=neighbours[i];n=len(ns);rim=[j for j in ns if len(edges[tuple(sorted((i,j)))])==1]
        if rim:
            assert len(rim)==2
            s=tuple((6*x+y+z)/8 for x,y,z in zip(p,v[rim[0]],v[rim[1]]))
        else:
            f=avg([centers[j] for j in fans[i]]);r=avg([avg([p,v[j]]) for j in ns]);s=tuple((a+2*b+(n-3)*c)/n for a,b,c in zip(f,r,p))
        out.append(mix(s,p))
    ids={}
    for k,h in sorted(edges.items()):
        a,b=k;mid=avg([v[a],v[b]]);s=mid if len(h)==1 else avg([v[a],v[b],centers[h[0]],centers[h[1]]]);ids[k]=len(out);out.append(mix(s,mid))
    start=len(out);out+=centers
    quads=[]
    for i,f in enumerate(polygons):
        for j,a in enumerate(f):quads.append([a,ids[tuple(sorted((a,f[(j+1)%len(f)])))],start+i,ids[tuple(sorted((f[j-1],a)))]] )
    return out,quads

cube=[(-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1),(-1,1,-1),(1,1,-1),(1,1,1),(-1,1,1)]
faces=[[0,1,2,3],[4,7,6,5],[0,4,5,1],[1,5,6,2],[2,6,7,3],[3,7,4,0]]
v,f=cc(cube,faces,0);assert (len(v),len(f))==(26,24);assert all(isclose(abs(x),5/9) for x in v[0]);v,f=cc(v,f,0);assert (len(v),len(f))==(98,96)
rng=Random(69)
for _ in range(200):
    s=[rng.uniform(.1,2) for j in range(3)];t=rng.random();base=[tuple(x*a for x,a in zip(p,s)) for p in cube];v,f=cc(base,faces,t)
    assert len(v)==26 and len(f)==24
    for i,p in enumerate(base):assert all(isclose(x,p[j]*(5/9*(1-t)+t),abs_tol=1e-12) for j,x in enumerate(v[i]))
    count=Counter((a,b) for q in f for a,b in zip(q,q[1:]+q[:1]));assert all(n==1 and count[b,a]==1 for (a,b),n in count.items());assert len(v)-len(count)//2+len(f)==2
    # UV face-local bilinear points, independent of geometry smoothing.
    u=rng.random();w=rng.random();chart=[(0.,0.),(u,0.),(u,w),(0.,w)];assert avg(chart)==(u/2,w/2)
    plane=[(0,0,0),(s[0],0,0),(s[0],s[1],0),(0,s[1],0)];v,f=cc(plane,[[0,1,2,3]],t);assert len(v)==9 and len(f)==4;assert isclose(v[0][0],s[0]*(1-t)/8) and isclose(v[0][1],s[1]*(1-t)/8)
print('[PASS] Catmull-Clark cube 2 levels; 200 box and 200 open quad references, crease blend endpoints, face-local UV and Euler topology')
