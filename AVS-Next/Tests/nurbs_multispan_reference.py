"""Independent comparison of homogeneous de Boor with Cox-de Boor basis.
Not an execution of Flutter/Rust. Tests clamped simple nonuniform knots.
"""
import random, math
from functools import lru_cache
rng=random.Random(81)
def basis_eval(c,w,p,k,t):
    if t==1:return c[-1]
    @lru_cache(None)
    def b(i,d):
        if d==0:return float(k[i]<=t<k[i+1])
        a=k[i+d]-k[i];z=k[i+d+1]-k[i+1]
        return ((t-k[i])/a*b(i,d-1) if a else 0)+((k[i+d+1]-t)/z*b(i+1,d-1) if z else 0)
    q=[b(i,p)*x for i,x in enumerate(w)];den=sum(q)
    return tuple(sum(a[j]*v for a,v in zip(c,q))/den for j in range(len(c[0])))
def deboor(c,w,p,k,span,t):
    d=[tuple(v*w[i] for v in c[i])+(w[i],) for i in range(span-p,span+1)]
    for r in range(1,p+1):
        for j in range(p,r-1,-1):
            i=span-p+j;den=k[i+p-r+1]-k[i];a=(t-k[i])/den if den else 0
            d[j]=tuple((1-a)*x+a*y for x,y in zip(d[j-1],d[j]))
    return tuple(v/d[p][-1] for v in d[p][:-1])
def close(a,b):return all(math.isclose(x,y,rel_tol=1e-10,abs_tol=1e-10) for x,y in zip(a,b))
checks=0
for _ in range(400):
    n=rng.randint(2,16);p=rng.randint(1,min(n-1,5));res=rng.randint(2,12)
    k=[0.]*(p+1)+sorted(rng.sample(range(1,999),n-p-1))[::1]+[1.]*(p+1)
    k=[float(x)/1000 if isinstance(x,int) else x for x in k]
    c=[(rng.uniform(-3,3),rng.uniform(-3,3),rng.uniform(-3,3),rng.uniform(.1,2),rng.uniform(-180,180)) for i in range(n)]
    w=[rng.uniform(.1,10) for i in range(n)]
    sampled=[]
    for span in range(p,n):
        for j in range(res):
            t=k[span]+(k[span+1]-k[span])*j/res
            a=deboor(c,w,p,k,span,t);b=basis_eval(c,w,p,k,t);assert close(a,b)
            assert all(min(q[i] for q in c)-1e-9<=a[i]<=max(q[i] for q in c)+1e-9 for i in range(5));sampled.append(a);checks+=1
        if span+1<n:assert close(deboor(c,w,p,k,span,k[span+1]),deboor(c,w,p,k,span+1,k[span+1]))
    sampled.append(c[-1]);assert close(sampled[0],c[0]);assert close(deboor(c,w,p,k,n-1,1.),c[-1]);assert len(sampled)==(n-p)*res+1
    # all unit weights reduce to polynomial B-spline and global weight scaling is invariant
    t=rng.random();span=next(i for i in range(p,n) if k[i]<=t<k[i+1]);assert close(deboor(c,w,p,k,span,t),deboor(c,[2*x for x in w],p,k,span,t))
    assert close(deboor(c,[1]*n,p,k,span,t),basis_eval(c,[1]*n,p,k,t))
# Exact rational quadratic quarter circle, independent analytic radius.
c=[(1.,0.),(1.,1.),(0.,1.)];w=[1.,math.sqrt(.5),1.];k=[0.,0.,0.,1.,1.,1.]
for j in range(101):
    a=deboor(c,w,2,k,2,j/100);assert math.isclose(math.hypot(*a),1.,abs_tol=1e-12)
print(f'[PASS] 400 nonuniform clamped NURBS layouts, {checks} basis comparisons, 101 exact rational circle samples; continuity, endpoints, attributes and counts')
