"""Independent fixed-topology brush formula, connected footprint and resampling checks.
Not an execution of Flutter code."""
import math,random
from collections import deque
R=random.Random(96)
def falloff(d,r):
 t=max(0,1-d/r);return t*t*(3-2*t)
for _ in range(500):
 r=R.uniform(.05,2);s=R.random();p=R.random();d=R.uniform(0,r);w=falloff(d,r)*s*p
 # Cubic Hermite basis versus equivalent expanded polynomial.
 u=d/r;assert abs(w-(1-3*u*u+2*u*u*u)*s*p)<1e-12
 delta=w*r*.12;assert 0<=delta<=r*.12
 assert abs((.25+delta)-(.25-delta)-2*delta)<1e-12
 # Flattening and pinch contract the signed normal and tangent distances.
 z=R.uniform(-1,1);x=R.uniform(-1,1)
 assert abs(z*(1-.5*w))<=abs(z)+1e-12
 assert abs(x*(1-.25*w))<=abs(x)+1e-12
 # A simultaneous Laplacian step is a convex combination, no overshoot.
 ns=[R.uniform(-1,1) for j in range(4)];v=R.uniform(-1,1);a=.35*w
 q=(1-a)*v+a*sum(ns)/4;assert min([v]+ns)-1e-12<=q<=max([v]+ns)+1e-12
# BFS eligibility must not jump between near but disconnected layers.
for _ in range(300):
 n=R.randrange(3,15);eligible={i for i in range(2*n) if R.random()<.8}|{0}
 adj=[{j for j in (i-1,i+1) if i//n==j//n and 0<=j<2*n} for i in range(2*n)]
 found={0};queue=deque([0])
 while queue:
  for j in adj[queue.popleft()]&eligible-found:found.add(j);queue.append(j)
 # Independent connected interval on path graph.
 stop=next((i for i in range(n) if i not in eligible),n);assert found==set(range(stop))
# Symmetry overlap max preserves central plane and prevents double strength.
for _ in range(300):
 x=R.uniform(-2,2);c=R.uniform(0,1);r=R.uniform(.05,2)
 w=max(falloff(abs(x-c),r),falloff(abs(x+c),r));mirror=max(falloff(abs(-x-c),r),falloff(abs(-x+c),r))
 assert abs(w-mirror)<1e-12 and 0<=w<=1
# Fixed distance resampling is independent of event density on a straight stroke.
def samples(xs):
 remaining=6.;out=[xs[0]]
 for a,b in zip(xs,xs[1:]):
  along=remaining
  while along<=b-a:out.append(a+along);along+=6
  remaining=along-(b-a)
 return out
for _ in range(300):
 length=R.randrange(1,600);xs=sorted({0,length,*[R.randrange(length+1) for j in range(40)]});assert samples(xs)==list(range(0,length+1,6))
print('[PASS] 500 brush formula cases, 300 connected footprints, 300 symmetry cases, 300 resampling cases')
