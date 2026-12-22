"""SDK-free parity-region reference; previous planar triangulation reused per region.
Checks analytic area/volume and topology, not execution of the application.
"""
import math,random
from collections import Counter
from multi_hole_curve_reference import cap,area,inside,hit

def depths(loops):
    d=[0]*len(loops)
    for i,a in enumerate(loops):
        for j,b in enumerate(loops[:i]):
            if any(hit(x,y,u,v) for x,y in zip(a,a[1:]+a[:1]) for u,v in zip(b,b[1:]+b[:1])):
                raise ValueError('touch or cross')
            d[i]+=inside(b,a[0]);d[j]+=inside(a,b[0])
    return d

def triangulate(loops):
    d=depths(loops);offsets=[0]
    for q in loops:offsets.append(offsets[-1]+len(q))
    out=[]
    for i,a in enumerate(loops):
        if d[i]%2:continue
        children=[j for j,b in enumerate(loops) if d[j]==d[i]+1 and inside(a,b[0])]
        _,t=cap(a,[loops[j] for j in children]);ids=[k for j in [i]+children for k in range(offsets[j],offsets[j+1])]
        out.extend(tuple(ids[k] for k in tri) for tri in t)
    return d,sum(loops,[]),out

def sweep(loops,d,p,t,rings,length,caps):
    n=len(p);v=[(length*i/(rings-1),*q) for i in range(rings) for q in p];f=[];off=0
    for l,q in enumerate(loops):
        m=len(q)
        for i in range(rings-1):
            for j in range(m):
                a=i*n+off+j;b=i*n+off+(j+1)%m;c=b+n;e=a+n
                f.extend([(a,b,c),(a,c,e)] if d[l]%2==0 else [(a,c,b),(a,e,c)])
        off+=m
    if caps:
        for a,b,c in t:f.extend([(a,c,b),((rings-1)*n+a,(rings-1)*n+b,(rings-1)*n+c)])
    even=sum(x%2==0 for x in d);odd=len(d)-even
    assert len(t)==n+2*odd-2*even
    assert len(f)==2*(rings-1)*n+(2*len(t) if caps else 0)
    es=Counter((a,b) for tri in f for a,b in zip(tri,tri[1:]+tri[:1]))
    assert all(x==1 for x in es.values())
    assert sum(e[::-1] not in es for e in es)==(0 if caps else 2*n)
    assert len(v)-len({tuple(sorted(e)) for e in es})+len(f)==(2*(even-odd) if caps else 0)
    if caps:
        def triple(a,b,c):return a[0]*(b[1]*c[2]-b[2]*c[1])+a[1]*(b[2]*c[0]-b[0]*c[2])+a[2]*(b[0]*c[1]-b[1]*c[0])
        vol=sum(triple(v[a],v[b],v[c])/6 for a,b,c in f)
        assert math.isclose(vol,length*sum((-1)**x*area(q) for x,q in zip(d,loops)),abs_tol=1e-8)

def square(x,y,r):return [(x-r,y-r),(x+r,y-r),(x+r,y+r),(x-r,y+r)]
rng=random.Random(80)
for i in range(200):
    mode=i%4
    if mode==0: loops=[square(x,y,rng.uniform(.18,.38)) for x,y in [(-1,-1),(1,-1),(-1,1),(1,1)]];expected=[0]*4
    elif mode==1:loops=[square(-1,0,.7),square(-1,0,rng.uniform(.2,.4)),square(1,0,.7),square(1,0,rng.uniform(.2,.4))];expected=[0,1,0,1]
    elif mode==2:loops=[square(-.9,0,.8),square(-.9,0,.5),square(-.9,0,rng.uniform(.1,.3)),square(1.1,0,.45)];expected=[0,1,2,0]
    else:loops=[square(0,0,r) for r in [1.7,1.2,.7,rng.uniform(.1,.35)]];expected=[0,1,2,3]
    order=list(range(4));rng.shuffle(order);loops=[loops[j] for j in order];expected=[expected[j] for j in order]
    d,p,t=triangulate(loops);assert d==expected
    assert math.isclose(sum(area([p[j] for j in tri]) for tri in t),sum((-1)**x*area(q) for x,q in zip(d,loops)),abs_tol=1e-9)
    for caps in (False,True):sweep(loops,d,p,t,rng.randint(2,5),rng.uniform(.5,2),caps)
for loops in ([square(0,0,1),square(1.5,0,.5)],[square(0,0,1),square(.9,0,.5)],[square(0,0,1)]*2):
    try:depths(loops)
    except ValueError:pass
    else:raise AssertionError('invalid contour accepted')
print('[PASS] 400 hierarchy sweeps (200 permuted layouts), analytic area/volume, winding, Euler, boundary and 3 invalid layouts')
