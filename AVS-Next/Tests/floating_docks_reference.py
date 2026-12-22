"""Independent geometry oracle; does not execute Flutter production code."""
import random, math
rng=random.Random(111)
def fit(r,a):
 x,y,w,h=r;aw,ah=a
 w=min(aw,max(min(260,aw),w));h=min(ah,max(min(220,ah),h))
 return min(aw-w,max(0,x)),min(ah-h,max(0,y)),w,h
for _ in range(10000):
 a=(rng.uniform(40,4000),rng.uniform(40,3000));r=tuple(rng.uniform(-1000,6000) for _ in range(2))+tuple(rng.uniform(1,6000) for _ in range(2));x,y,w,h=fit(r,a)
 assert 0<=x<=a[0]-w and 0<=y<=a[1]-h and min(260,a[0])<=w<=a[0] and min(220,a[1])<=h<=a[1]
 dx,dy=rng.choice([(-1,0),(1,0),(0,1),(-1,1),(1,1)]);u,v=rng.uniform(-8000,8000),rng.uniform(-8000,8000)
 l=max(0,min(x+w-min(260,a[0]),x+u)) if dx<0 else x
 rr=min(a[0],max(x+min(260,a[0]),x+w+u)) if dx>0 else x+w
 b=min(a[1],max(y+min(220,a[1]),y+h+v)) if dy>0 else y+h
 assert l>=0 and y>=0 and rr<=a[0]+1e-9 and b<=a[1]+1e-9 and rr-l>=min(260,a[0])-1e-9 and b-y>=min(220,a[1])-1e-9
 if dx<0:assert math.isclose(rr,x+w)
 if dx>0:assert l==x
print('[PASS] 10000 independent floating bounds and anchored resize cases (Python oracle)')
