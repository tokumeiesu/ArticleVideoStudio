"""Independent reference for a homothetic annulus, not Dart/Rust execution."""
import math, random
from collections import Counter
rng=random.Random(78)
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def area(p):return sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(p,p[1:]+p[:1]))/2
for case in range(300):
 n=rng.randint(3,24);rings=rng.randint(2,8);h=rng.uniform(.05,.95);length=rng.uniform(.5,3);aspect=rng.uniform(.25,2)
 # Radial simple/star-shaped profile, with alternating or random radii.
 p=[(r*math.cos(2*math.pi*j/n),r*aspect*math.sin(2*math.pi*j/n)) for j in range(n) for r in [rng.uniform(.3,1.2)]]
 assert area(p)>0
 for caps in (False,True):
  v=[(length*i/(rings-1),x*scale,y*scale) for i in range(rings) for scale in (1,h) for x,y in p];f=[]
  for i in range(rings-1):
   for j in range(n):
    a=i*2*n+j;b=i*2*n+(j+1)%n;c=b+2*n;d=a+2*n
    f.extend([(a,b,c),(a,c,d),(a+n,c+n,b+n),(a+n,d+n,c+n)])
  if caps:
   for base,rev in ((0,True),(2*n*(rings-1),False)):
    for j in range(n):
     k=(j+1)%n
     for t in ((j,k,k+n),(j,k+n,j+n)):
      f.append(tuple(base+a for a in (t[::-1] if rev else t)))
  assert len(v)==2*n*rings and len(f)==4*n*(rings-1)+(4*n if caps else 0)
  edges=Counter((a,b) for t in f for a,b in zip(t,t[1:]+t[:1]));assert max(edges.values())==1
  assert sum((b,a) not in edges for a,b in edges)==(0 if caps else 4*n)
  assert len(v)-len({tuple(sorted(e)) for e in edges})+len(f)==0
  if caps:
   vol=sum(dot(v[a],cross(v[b],v[c]))/6 for a,b,c in f);assert math.isclose(vol,area(p)*(1-h*h)*length,rel_tol=1e-10,abs_tol=1e-10)
  # Annular cap sector areas, independent shoelace formula.
  sectors=sum(area([p[j],p[(j+1)%n],tuple(h*x for x in p[(j+1)%n]),tuple(h*x for x in p[j])]) for j in range(n))
  assert math.isclose(sectors,area(p)*(1-h*h),rel_tol=1e-10,abs_tol=1e-10)
print('[PASS] 600 hollow sweeps: annular area, analytic volume, winding, open rims, Euler and counts')
