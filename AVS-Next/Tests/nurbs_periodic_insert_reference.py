"""Independent periodic and homogeneous knot insertion reference; not SDK code."""
import math, random
from functools import lru_cache
rng=random.Random(82)
def evaluate(c,w,p,k,t):
    if t==1:return c[-1]
    @lru_cache(None)
    def b(i,d):
        if d==0:return float(k[i]<=t<k[i+1])
        a=k[i+d]-k[i];z=k[i+d+1]-k[i+1]
        return ((t-k[i])/a*b(i,d-1) if a else 0)+((k[i+d+1]-t)/z*b(i+1,d-1) if z else 0)
    q=[b(i,p)*x for i,x in enumerate(w)];den=sum(q)
    return tuple(sum(a[j]*v for a,v in zip(c,q))/den for j in range(len(c[0])))
def de_boor(c,w,p,k,s,t):
    d=[tuple(v*w[i] for v in c[i])+(w[i],) for i in range(s-p,s+1)]
    for r in range(1,p+1):
        for j in range(p,r-1,-1):
            i=s-p+j;a=(t-k[i])/(k[i+p-r+1]-k[i])
            d[j]=tuple(x*(1-a)+y*a for x,y in zip(d[j-1],d[j]))
    return tuple(v/d[p][-1] for v in d[p][:-1])
def close(a,b):return all(math.isclose(x,y,rel_tol=1e-9,abs_tol=1e-9) for x,y in zip(a,b))
def make(n):return [(rng.uniform(-3,3),rng.uniform(-3,3),rng.uniform(-3,3),rng.uniform(.1,2),rng.uniform(-180,180)) for _ in range(n)],[rng.uniform(.1,10) for _ in range(n)]
checks=0
for _ in range(300):
    n=rng.randint(3,16);p=rng.randint(1,min(n-1,5));res=rng.randint(2,12);c,w=make(n);c=c+c[:p];w=w+w[:p];k=[i/(n+2*p) for i in range(n+2*p+1)]
    assert close(de_boor(c,w,p,k,p,k[p]),de_boor(c,w,p,k,n+p-1,k[n+p]))
    assert close(evaluate(c,w,p,k,k[p]),evaluate(c,w,p,k,k[n+p]))
    pts=[]
    for s in range(p,n+p):
        for j in range(res):
            t=k[s]+(k[s+1]-k[s])*j/res;a=de_boor(c,w,p,k,s,t);assert close(a,evaluate(c,w,p,k,t));pts.append(a);checks+=1
    assert len(pts)==n*res
    # No duplicated seam ring; for a regular closed section the ring mesh is toroidal.
    m=5;v=len(pts)*m;f=2*v;edges=set();edge_counts={}
    for i in range(len(pts)):
        for j in range(m):
            a=i*m+j;b=i*m+(j+1)%m;d=((i+1)%len(pts))*m+j;e=((i+1)%len(pts))*m+(j+1)%m
            for tri in ((a,b,e),(a,e,d)):
                for x,y in zip(tri,tri[1:]+tri[:1]):
                    key=tuple(sorted((x,y)));edge_counts[key]=edge_counts.get(key,0)+(1 if x<y else -1);edges.add(key)
    assert all(x==0 for x in edge_counts.values()) and v-len(edges)+f==0
ic=0
for _ in range(300):
    n=rng.randint(2,15);p=rng.randint(1,min(n-1,5));c,w=make(n);k=[0.]*(p+1)+[x/1000 for x in sorted(rng.sample(range(1,999),n-p-1))]+[1.]*(p+1)
    span=rng.randrange(p,n);t=(k[span]+k[span+1])/2;h=[tuple(x*wi for x in row)+(wi,) for row,wi in zip(c,w)];q=[]
    for i in range(n+1):
        if i<=span-p:q.append(h[i])
        elif i>span:q.append(h[i-1])
        else:
            a=(t-k[i])/(k[i+p]-k[i]);q.append(tuple(x*(1-a)+y*a for x,y in zip(h[i-1],h[i])))
    kk=k[:span+1]+[t]+k[span+1:];ww=[a[-1] for a in q];cc=[tuple(x/a[-1] for x in a[:-1]) for a in q]
    for x in [i/40 for i in range(41)]+[t]:
        assert close(evaluate(c,w,p,k,x),evaluate(cc,ww,p,kk,x));ic+=1
    assert len(kk)==len(cc)+p+1
print(f'[PASS] 300 periodic layouts, {checks} periodic basis comparisons, seam/torus topology; 300 knot insertions, {ic} position/radius/tilt comparisons')
