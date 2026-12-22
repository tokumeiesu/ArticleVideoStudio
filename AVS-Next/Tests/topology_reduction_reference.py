"""Independent geometric reference, not execution of Dart or Rust."""
from collections import defaultdict, Counter
from math import dist, sin, cos, pi
import random

def normal(v,t):
    a,b,c=(v[i] for i in t);u=[b[i]-a[i] for i in range(3)];w=[c[i]-a[i] for i in range(3)]
    return (u[1]*w[2]-u[2]*w[1],u[2]*w[0]-u[0]*w[2],u[0]*w[1]-u[1]*w[0])
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def topology(v,f):
    assert f and len({tuple(sorted(t)) for t in f})==len(f)
    edges=defaultdict(list);fans=defaultdict(lambda:defaultdict(set))
    for a,b,c in f:
        assert len({a,b,c})==3 and dot(normal(v,(a,b,c)),normal(v,(a,b,c)))>1e-12
        for x,y,z in [(a,b,c),(b,c,a),(c,a,b)]:
            edges[tuple(sorted((x,y)))].append(x<y);fans[x][y].add(z);fans[x][z].add(y)
    assert all(len(e)==1 or (len(e)==2 and e[0]!=e[1]) for e in edges.values())
    for fan in fans.values():
        assert all(1<=len(k)<=2 for k in fan.values());seen=set();todo=[next(iter(fan))]
        while todo:
            x=todo.pop()
            if x not in seen:seen.add(x);todo.extend(fan[x]-seen)
        assert len(seen)==len(fan)
    return edges

def remap(v,f,clusters):
    ids={i:i for i in range(len(v))};points=dict(enumerate(v))
    for cluster in clusters:
        root=min(cluster);points[root]=tuple(sum(v[j][k] for j in cluster)/len(cluster) for k in range(3))
        for j in cluster:ids[j]=root
    roots=sorted(set(ids.values()));idx={j:i for i,j in enumerate(roots)};out=[points[j] for j in roots];faces=[];src=[]
    for i,t in enumerate(f):
        q=tuple(idx[ids[j]] for j in t)
        if len(set(q))!=3:continue
        assert dot(normal(v,t),normal(out,q))>0;faces.append(q);src.append(i)
    topology(out,faces);return out,faces,src

rng=random.Random(64)
for trial in range(500):
    # Two independently indexed triangles sharing a noisy seam. Merge both pairs, preserve provenance.
    x=rng.uniform(.2,1.5);y=rng.uniform(.2,1.5);eps=rng.uniform(0,.0001)
    v=[(0,0,0),(x,0,0),(0,y,0),(x+eps,0,0),(x,y,0),(0,y+eps,0)];f=[(0,1,2),(3,4,5)]
    assert dist(v[1],v[3])<=.001 and dist(v[2],v[5])<=.001
    p,t,src=remap(v,f,[(1,3),(2,5)]);assert len(p)==4 and t==[(0,1,2),(1,3,2)] and src==[0,1]
    try:remap(v,f,[(1,3)])
    except AssertionError:pass
    else:raise AssertionError('disconnected fan accepted')
print('[PASS] 500 seam weld reference meshes, face provenance and disconnected vertex rejection')

# Generate an outward closed latitude mesh, and independently verify every legal local edge contraction.
def sphere(sides,rings):
    v=[(0,1,0)];f=[]
    for r in range(rings):
        theta=pi*(r+1)/(rings+1)
        v.extend((sin(theta)*cos(2*pi*i/sides),cos(theta),sin(theta)*sin(2*pi*i/sides)) for i in range(sides))
    bottom=len(v);v.append((0,-1,0))
    for i in range(sides):
        j=(i+1)%sides;f.append((0,1+j,1+i))
        for r in range(rings-1):
            a=1+r*sides+i;b=1+r*sides+j;c=a+sides;d=b+sides;f.extend([(a,b,d),(a,d,c)])
        f.append((bottom,1+(rings-1)*sides+i,1+(rings-1)*sides+j))
    return v,f
checked=0
for sides,rings in [(8,3),(12,5),(16,7)]:
    v,f=sphere(sides,rings);edges=topology(v,f);success=0
    # Test all short edges individually; local winding/duplicate/fan validation rejects unsafe ones.
    for a,b in edges:
        if dist(v[a],v[b])>.7:continue
        try:p,t,src=remap(v,f,[(a,b)])
        except AssertionError:continue
        e=topology(p,t);assert all(len(x)==2 for x in e.values());assert len(p)==len(v)-1 and len(t)==len(f)-2
        assert len(p)-len(e)+len(t)==2 and len(src)==len(t);success+=1
    assert success>0;checked+=success
print(f'[PASS] {checked} valid independent short-edge contractions on closed meshes; Euler, winding and provenance')
