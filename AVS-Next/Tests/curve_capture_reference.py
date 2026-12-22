"""Independent planar profile capture reference; not Flutter execution."""
import math,random
from itertools import pairwise
rng=random.Random(84)

def sample(p,res,closed):
    seg=list(pairwise(p+([p[0]] if closed else [])))
    return [(a[0]+(b[0]-a[0])*i/res,a[1]+(b[1]-a[1])*i/res) for a,b in seg for i in range(res)]+([] if closed else [p[-1]])

def reduce_points(p,closed):
    p=list(p)
    while len(p)>(3 if closed else 2):
        for i in range(0 if closed else 1,len(p) if closed else len(p)-1):
            a,b,c=p[i-1],p[i],p[(i+1)%len(p)]
            # Independent distance test: equality in triangle inequality, plus
            # directional projection to exclude folds and near-coincident edges.
            u=(b[0]-a[0],b[1]-a[1]);v=(c[0]-b[0],c[1]-b[1]);l=math.hypot(*u);m=math.hypot(*v)
            if l*m>1e-16 and sum(x*y for x,y in zip(u,v))>0 and abs(u[0]*v[1]-u[1]*v[0])<1e-10*math.hypot(u[0]+v[0],u[1]+v[1]):
                p.pop(i);break
        else:break
    return p

def area(p):return sum(a[0]*b[1]-a[1]*b[0] for a,b in pairwise(p+[p[0]]))/2

def close(a,b):return math.dist(a,b)<1e-9

def taper(p):
    if p[0][0]>p[-1][0]:p=p[::-1]
    a,b=p[0][0],p[-1][0]
    if b-a<1e-6:raise ValueError('span')
    q=[((x-a)/(b-a),y) for x,y in p]
    if any(not .1<=y<=2 for x,y in q) or any(b[0]-a[0]<1e-6 for a,b in pairwise(q)):raise ValueError('monotone/range')
    return q

def interp(p,t):
    for a,b in pairwise(p):
        if t<=b[0]+1e-14:return a[1]+(b[1]-a[1])*(t-a[0])/(b[0]-a[0])
    raise AssertionError(t)

for i in range(300):
    n=rng.randrange(3,13);rx,ry=rng.uniform(.2,1),rng.uniform(.2,1);cx,cy=rng.uniform(-.4,.4),rng.uniform(-.4,.4)
    p=[(cx+rx*math.cos(2*math.pi*j/n),cy+ry*math.sin(2*math.pi*j/n)) for j in range(n)]
    if i%2:p.reverse()
    q=reduce_points(sample(p,rng.randrange(2,33),True),True)
    assert len(q)==n and all(any(close(a,b) for b in q) for a in p)
    if area(q)<0:q.reverse()
    assert math.isclose(area(q),abs(area(p)),abs_tol=1e-10)
for i in range(300):
    n=rng.randrange(2,12);x=sorted(rng.sample(range(1,200),n));p=[(a/50-2,rng.uniform(.11,1.99)) for a in x]
    if i%2:p.reverse()
    dense=sample(p,rng.randrange(2,33),False);q=taper(reduce_points(dense,False));expected=taper(p)
    assert q[0][0]==0 and q[-1][0]==1
    for j in range(101):assert math.isclose(interp(q,j/100),interp(expected,j/100),abs_tol=1e-9)
for p in [[(0,1),(1,1),(.5,1.5),(2,1)],[(0,0),(1,1)],[(0,1),(0,2)]]:
    try:taper(p)
    except ValueError:pass
    else:raise AssertionError(p)
print('[PASS] independent capture: 300 polygon resampling/orientation cases, 300 taper layouts and 30,300 interpolation checks; invalid taper rejection')
