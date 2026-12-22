"""Independent planar knife reference: polygon areas, swept shared boundary,
per-corner UV interpolation, and Euler/boundary invariants. Not Dart execution."""
import math,random,collections
R=random.Random(85)
def cross(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def area(p):return sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(p,p[1:]+p[:1]))/2
def mix(a,b,t):return tuple(x+(y-x)*t for x,y in zip(a,b))
def ear(poly,p):
 r=poly[:];out=[]
 while len(r)>3:
  for i,b in enumerate(r):
   a,c=r[i-1],r[(i+1)%len(r)]
   if cross(p[a],p[b],p[c])<=1e-9:continue
   if any(min(cross(p[a],p[b],p[j]),cross(p[b],p[c],p[j]),cross(p[c],p[a],p[j]))>=-1e-9 for j in r if j not in (a,b,c)):continue
   out.append((a,b,c));r.pop(i);break
  else:raise AssertionError('ear')
 assert cross(*(p[j] for j in r))>1e-9;return out+[tuple(r)]
def arc(n,a,b,x,y):
 ids=[x];i=(a+1)%n
 while True:
  ids.append(i)
  if i==b:break
  i=(i+1)%n
 return ids+[y]
for case in range(400):
 n=R.randint(3,24);p=[(math.cos(2*math.pi*i/n),math.sin(2*math.pi*i/n)) for i in range(n)];a,b=R.sample(range(n),2);t,s=R.uniform(.1,.9),R.uniform(.1,.9)
 x=mix(p[a],p[(a+1)%n],t);y=mix(p[b],p[(b+1)%n],s)
 # Ordered interior bends along the chord, slightly toward center, so simple.
 bends=[]
 for i in range(case%5):
  z=mix(x,y,(i+1)/(case%5+1));bends.append(tuple(c*(1-R.uniform(.015,.07)) for c in z))
 # Use radial contraction with a single scalar to guarantee convex interior.
 bends=[mix(mix(x,y,(i+1)/(case%5+1)),(0.,0.),.04+.02*math.sin(i+1)) for i in range(case%5)]
 path=[x]+bends+[y];p2=p+path;ids=list(range(n,len(p2)));left=arc(n,a,b,ids[0],ids[-1])+ids[-2:0:-1];right=arc(n,b,a,ids[-1],ids[0])+ids[1:-1]
 fs=ear(left,p2)+ear(right,p2);assert len(fs)==n+2*len(bends)
 assert abs(sum(cross(*(p2[j] for j in f))/2 for f in fs)-area(p))<1e-8
 counts=collections.Counter(tuple(sorted((f[i],f[(i+1)%3]))) for f in fs for i in range(3));assert max(counts.values())==2 and sum(c==1 for c in counts.values())==n+2
 assert len(p2)-len(counts)+len(fs)==1
 assert all(counts[tuple(sorted(pair))]==2 for pair in zip(ids,ids[1:]))
 # Affine per-face UV values need not match across the edge seam.
 for k,frac,pos in [(a,t,x),(b,s,y)]:
  q,r=p[k],p[(k+1)%n];uv=lambda v:(2*v[0]+3*v[1]+4,-v[0]+.5*v[1]);assert math.dist(mix(uv(q),uv(r),frac),uv(pos))<1e-12
 # Adjacent triangle transition with collinear split, preserving 2 triangles.
 q,r=p[a],p[(a+1)%n];m=mix(q,r,.5);z=(m[0]*1.5,m[1]*1.5);neighbor=[r,x,q,z];tris=ear(list(range(4)),neighbor);assert len(tris)==2 and abs(sum(cross(*(neighbor[j] for j in f))/2 for f in tris)-area(neighbor))<1e-8
print('[PASS] 400 planar knife paths, area, boundary/Euler, shared split and affine UV reference')
