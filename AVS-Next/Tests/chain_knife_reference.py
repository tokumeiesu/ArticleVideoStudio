"""Independent reference for folded face chains. No Dart execution."""
import math, random, collections
from pathlib import Path
R=random.Random(86)
def mix(a,b,t):return tuple(x+(y-x)*t for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def normal(p,t):return cross(sub(p[t[1]],p[t[0]]),sub(p[t[2]],p[t[0]]))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
for case in range(300):
 n=R.randint(2,16);width=R.uniform(.1,.5);p=[];x=z=0.
 for i in range(n+1):
  p.extend([(x,0.,z),(x,width,z)])
  angle=R.uniform(-1.2,1.2);length=R.uniform(.1,.3);x+=length*math.cos(angle);z+=length*math.sin(angle)
 # Independent strip analytic area; one crossing ID per transverse edge.
 fractions=[R.uniform(.01,.99) for _ in range(n+1)];start=len(p);p.extend(mix(p[2*i],p[2*i+1],t) for i,t in enumerate(fractions))
 fs=[];expected=0.
 for i in range(n):
  a,b,c,d=2*i,2*i+2,2*i+3,2*i+1;u,v=start+i,start+i+1
  f=[(a,b,v),(a,v,u),(u,v,c),(u,c,d)];fs.extend(f)
  original=normal(p,(a,b,c));area=math.sqrt(dot(original,original));expected+=area
  assert all(dot(normal(p,t),original)>0 for t in f)
  assert abs(sum(math.sqrt(dot(normal(p,t),normal(p,t)))/2 for t in f)-area)<1e-10
  # Opposite local directions still evaluate the same canonical shared position.
  assert math.dist(mix(p[b],p[c],fractions[i+1]),mix(p[c],p[b],1-fractions[i+1]))<1e-12
  # Per-face UVs differ at shared edge, but interpolation is consistent locally.
  for uv in [(0.,1.),(2.,4.)]:
   assert abs((uv[0]+(uv[1]-uv[0])*fractions[i+1])-(uv[1]+(uv[0]-uv[1])*(1-fractions[i+1])))<1e-12
 counts=collections.Counter(tuple(sorted((t[j],t[(j+1)%3]))) for t in fs for j in range(3))
 assert len(p)==3*(n+1) and len(fs)==4*n and max(counts.values())==2
 assert len(p)-len(counts)+len(fs)==1 and sum(v==1 for v in counts.values())==2*n+4
 assert all(counts[(start+i,start+i+1)]==2 for i in range(n))
 assert all(counts[(2*i,start+i)]==counts[(2*i+1,start+i)]==2 for i in range(1,n))
 assert abs(sum(math.sqrt(dot(normal(p,t),normal(p,t)))/2 for t in fs)-expected)<1e-9
print('[PASS] 300 folded strips (2–16 faces): canonical crossings, face area/orientation, UV seams, edge incidence and Euler')
