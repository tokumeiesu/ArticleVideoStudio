"""Independent semi-sharp (persistent weight) CC arithmetic and provenance oracle.
This is not Dart/Rust execution."""
from random import Random
from math import isclose
from catmull_clark_reference import cube,faces,cc
from collections import defaultdict

def lerp(a,b,w): return tuple(x+(y-x)*w for x,y in zip(a,b))
def avg(points): return tuple(sum(x)/len(points) for x in zip(*points))
def key(a,b): return tuple(sorted((a,b)))
def split(m,ids): return {k:w for (a,b),w in m.items() for k in [key(a,ids[a,b]),key(b,ids[a,b])]}

edges=defaultdict(list)
for i,p in enumerate(faces):
    for a,b in zip(p,p[1:]+p[:1]):edges[key(a,b)].append(i)
ids={e:8+i for i,e in enumerate(sorted(edges))}
assert (0,2) not in ids and (0,1) in ids
smooth,quads=cc(cube,faces,0)
rng=Random(70)
for _ in range(1000):
    w2,w3,wv,retain=sorted([rng.random(),rng.random()],reverse=True)+[rng.random(),rng.random()]
    p=cube[0]; crease=tuple((6*x+y+z)/8 for x,y,z in zip(p,cube[1],cube[3]))
    out=lerp(lerp(lerp(lerp(smooth[0],crease,w2),p,w3),p,wv),p,retain)
    # Expand the affine coefficients independently.
    a=(1-w2)*(1-w3)*(1-wv)*(1-retain); b=w2*(1-w3)*(1-wv)*(1-retain)
    assert all(isclose(q,a*x+b*y+(1-a-b)*z,abs_tol=1e-12) for q,x,y,z in zip(out,smooth[0],crease,p))
    k=rng.choice(list(ids));w=rng.random();mid=avg([cube[k[0]],cube[k[1]]]);s=smooth[ids[k]]
    out=lerp(lerp(s,mid,w),mid,retain);blend=w+retain-w*retain
    assert all(isclose(q,x*(1-blend)+y*blend,abs_tol=1e-12) for q,x,y in zip(out,s,mid))
    m={e:rng.random() for e in rng.sample(list(ids),rng.randint(1,12))};child=split(m,ids)
    assert len(child)==2*len(m)
    actual={key(a,b) for f in quads for a,b in zip(f,f[1:]+f[:1])};assert child.keys()<=actual
    child_ids={e:26+i for i,e in enumerate(sorted(actual))};grand=split(child,child_ids);assert len(grand)==4*len(m)
    assert sorted(grand.values())==sorted([w for w in m.values() for _ in range(4)])
assert lerp(lerp(smooth[0],cube[0],1),cube[0],0)==cube[0]
print('[PASS] 1000 independent crease affine, edge blend and two-stage weight provenance cases')
