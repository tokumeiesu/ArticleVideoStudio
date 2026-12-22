"""Independent reference for simple radial concave caps, extrusion and open strips.
Not an invocation of Dart or Rust implementation."""
import math, random
from collections import Counter
rng=random.Random(77)
def cross(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def area(p):return sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(p,p[1:]+p[:1]))/2
def ears(p):
 ids=list(range(len(p)));out=[]
 while len(ids)>3:
  for i,b in enumerate(ids):
   a,c=ids[i-1],ids[(i+1)%len(ids)]
   if cross(p[a],p[b],p[c])<=1e-8:continue
   if any(min(cross(p[a],p[b],p[j]),cross(p[b],p[c],p[j]),cross(p[c],p[a],p[j]))>=-1e-8 for j in ids if j not in (a,b,c)):continue
   out.append((a,b,c));ids.remove(b);break
  else:raise AssertionError('no ear')
 out.append(tuple(ids));return out
def edge_counts(f):
 e=Counter();orient=Counter()
 for t in f:
  for a,b in zip(t,t[1:]+t[:1]):
   k=tuple(sorted((a,b)));e[k]+=1;orient[k]+=1 if a<b else -1
 return e,orient
for _ in range(250):
 n=rng.choice(range(6,25,2));p=[]
 for j in range(n):
  a=math.tau*j/n;r=rng.uniform(.8,1.2) if j%2==0 else rng.uniform(.22,.32);p.append((r*math.cos(a),r*math.sin(a)))
 t=ears(p);assert len(t)==n-2 and all(cross(*(p[i] for i in tri))>0 for tri in t)
 assert math.isclose(sum(cross(*(p[i] for i in tri))/2 for tri in t),area(p),abs_tol=1e-9)
 f=[(j,(j+1)%n,(j+1)%n+n) for j in range(n)]+[(j,(j+1)%n+n,j+n) for j in range(n)]+[(a,c,b) for a,b,c in t]+[(a+n,b+n,c+n) for a,b,c in t]
 e,o=edge_counts(f);assert all(v==2 for v in e.values()) and not any(o.values());assert 2*n-len(e)+len(f)==2
 # signed volume via determinant, for two planar caps and straight sides
 h=rng.uniform(.2,3);v=[(x,y,z) for z in (0,h) for x,y in p]
 def det(a,b,c):return a[0]*(b[1]*c[2]-b[2]*c[1])-a[1]*(b[0]*c[2]-b[2]*c[0])+a[2]*(b[0]*c[1]-b[1]*c[0])
 assert math.isclose(sum(det(*(v[i] for i in tri))/6 for tri in f),area(p)*h,abs_tol=1e-9)
for _ in range(250):
 n=rng.randint(2,24);rings=rng.randint(2,33);p=[(-1+2*j/(n-1),rng.uniform(-.3,.3)) for j in range(n)]
 f=[]
 for i in range(rings-1):
  for j in range(n-1):
   a=i*n+j;b=a+1;c=b+n;d=a+n;f.extend([(a,b,c),(a,c,d)])
 e,o=edge_counts(f);assert len(f)==2*(rings-1)*(n-1) and rings*n-len(e)+len(f)==1
 assert sum(x==1 for x in e.values())==2*(rings+n-2) and all(o[k]==0 for k in e if e[k]==2)
 lengths=[math.dist(a,b) for a,b in zip(p,p[1:])];u=[0]+[sum(lengths[:i])/sum(lengths) for i in range(1,n)];assert math.isclose(u[-1],1) and all(a<b for a,b in zip(u,u[1:]))
for _ in range(500):
 x0,x1=sorted(rng.sample(range(1,99),2));p=[(0,rng.uniform(.1,2)),(x0/100,rng.uniform(.1,2)),(x1/100,rng.uniform(.1,2)),(1,rng.uniform(.1,2))]
 i=rng.randrange(3);a,b=p[i:i+2];t=rng.random();x=(1-t)*a[0]+t*b[0];y=a[1]+(b[1]-a[1])*(x-a[0])/(b[0]-a[0]);assert math.isclose(y,(1-t)*a[1]+t*b[1]);assert min(a[1],b[1])-1e-12<=y<=max(a[1],b[1])+1e-12
print('[PASS] 250 concave caps/extrusion area volume winding Euler; 250 open strips boundary/UV; 500 piecewise taper samples')
