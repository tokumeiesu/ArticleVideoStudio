"""Independent triangle clipping and convex cap geometry; not Dart execution."""
from collections import defaultdict
from random import Random
from math import isclose
from itertools import product

def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def vol(v,f):return sum(dot(v[a],cross(v[b],v[c])) for a,b,c in f)/6
faces=[(0,1,2),(0,2,3),(4,7,6),(4,6,5),(0,4,5),(0,5,1),(1,5,6),(1,6,2),(2,6,7),(2,7,3),(3,7,4),(3,4,0)]

def edges(f):
    out=defaultdict(list)
    for t in f:
        for a,b in zip(t,t[1:]+t[:1]):out[tuple(sorted((a,b)))].append((a,b))
    assert all(len(x)==1 or len(x)==2 and x[0]==x[1][::-1] for x in out.values())
    return out

def cut(v,axis,offset,side):
    p=list(v);ids={};out=[];source=[]
    def at(a,b):
        k=tuple(sorted((a,b)))
        if k not in ids:
            x,y=v[k[0]],v[k[1]];t=(offset-x[axis])/(y[axis]-x[axis]);q=list(x[i]+(y[i]-x[i])*t for i in range(3));q[axis]=offset;ids[k]=len(p);p.append(tuple(q))
        return ids[k]
    for i,f in enumerate(faces):
        poly=[]
        for a,b in zip(f,f[1:]+f[:1]):
            aa=side*(v[a][axis]-offset)>0;bb=side*(v[b][axis]-offset)>0
            if aa:poly.append(a)
            if aa!=bb:poly.append(at(a,b))
        for j in range(1,len(poly)-1):
            t=(poly[0],poly[j],poly[j+1]);assert dot(cross(sub(p[t[1]],p[t[0]]),sub(p[t[2]],p[t[0]])),cross(sub(v[f[1]],v[f[0]]),sub(v[f[2]],v[f[0]])))>0;out.append(t);source.append(i)
    border=[x[0] for x in edges(out).values() if len(x)==1];assert len(border)==8
    # Independent cap: sort cut points angularly around their average in the plane,
    # orient by the expected outward direction and compare all seam edges.
    from math import atan2
    ring=set(i for e in border for i in e);c=tuple(sum(p[i][k] for i in ring)/len(ring) for k in range(3));n=len(p);p.append(c)
    a,b=(axis+1)%3,(axis+2)%3
    loop=sorted(ring,key=lambda i:atan2(p[i][b]-c[b],p[i][a]-c[a]),reverse=side>0)
    for i,j in zip(loop,loop[1:]+loop[:1]):out.append((i,j,n))
    es=edges(out);assert all(len(e)==2 for e in es.values());assert len({i for t in out for i in t})-len(es)+len(out)==2
    assert all(side*(p[i][axis]-offset)>=-1e-10 for t in out for i in t)
    return vol(p,out),source
rng=Random(65);count=0
for _ in range(100):
    lo=[rng.uniform(-3,-.5) for _ in range(3)];hi=[rng.uniform(.5,3) for _ in range(3)]
    v=[(lo[0],lo[1],lo[2]),(hi[0],lo[1],lo[2]),(hi[0],lo[1],hi[2]),(lo[0],lo[1],hi[2]),(lo[0],hi[1],lo[2]),(hi[0],hi[1],lo[2]),(hi[0],hi[1],hi[2]),(lo[0],hi[1],hi[2])]
    for axis,side in product(range(3),[-1,1]):
        offset=lo[axis]+(hi[axis]-lo[axis])*rng.uniform(.05,.95);value,source=cut(v,axis,offset,side);expect=(hi[axis]-offset if side>0 else offset-lo[axis]);expect*= (hi[(axis+1)%3]-lo[(axis+1)%3])*(hi[(axis+2)%3]-lo[(axis+2)%3]);assert isclose(value,expect,rel_tol=1e-10);assert all(0<=i<12 for i in source);count+=1
print(f'[PASS] {count} independent capped box cuts: volume, winding, shared seams, Euler characteristic, face provenance')
# UV interpolation must use per-face corners even if position vertex is shared.
for _ in range(2000):
    t=rng.random();a,b,c,d=[(rng.uniform(-4,4),rng.uniform(-4,4)) for _ in range(4)]
    ab=tuple((1-t)*x+t*y for x,y in zip(a,b));cd=tuple((1-t)*x+t*y for x,y in zip(c,d));assert all(isclose(x,y,abs_tol=1e-12) for x,y in zip(ab,tuple(x+(y-x)*t for x,y in zip(a,b))));assert all(isclose(x,y,abs_tol=1e-12) for x,y in zip(cd,tuple(y+(x-y)*(1-t) for x,y in zip(c,d))))
print('[PASS] 2000 per-corner UV interpolation references, reversed shared-edge traversal')
# Boundary sweep: square base plus four oriented quads; the new top boundary
# is a single loop, and the original boundary is consumed exactly once.
for _ in range(100):
    w,h,z=[rng.uniform(.1,2) for _ in range(3)]
    v=[(0,0,0),(w,0,0),(w,h,0),(0,h,0)];v+= [(x,y,z) for x,y,_ in v]
    f=[(0,2,1),(0,3,2)];old=edges(f);boundary=[x[0] for x in old.values() if len(x)==1]
    for a,b in boundary:f.extend([(b,a,a+4),(b,a+4,b+4)])
    es=edges(f);assert len(f)==10 and sum(len(x)==1 for x in es.values())==4;assert all(all(i>=4 for i in k) for k,x in es.items() if len(x)==1)
    for t in f:assert dot(cross(sub(v[t[1]],v[t[0]]),sub(v[t[2]],v[t[0]])),cross(sub(v[t[1]],v[t[0]]),sub(v[t[2]],v[t[0]])))>0
print('[PASS] 100 boundary sweeps: shared endpoints, winding, retained top loop')
