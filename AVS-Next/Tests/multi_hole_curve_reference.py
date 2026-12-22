"""Independent reference of the bounded planar triangulation; not native execution."""
import math,random
from collections import Counter
E=1e-8
def cross(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def on(a,b,c):return abs(cross(a,b,c))<=E and all(min(x,y)-E<=z<=max(x,y)+E for x,y,z in zip(a,b,c))
def hit(a,b,c,d):
 x,y,z,w=cross(a,b,c),cross(a,b,d),cross(c,d,a),cross(c,d,b)
 return ((x>E and y<-E or x<-E and y>E) and (z>E and w<-E or z<-E and w>E)) or any((on(a,b,c),on(a,b,d),on(c,d,a),on(c,d,b)))
def inside(poly,p):
 if any(on(a,b,p) for a,b in zip(poly,poly[1:]+poly[:1])):return False
 return sum((a[1]>p[1])!=(b[1]>p[1]) and p[0]<(b[0]-a[0])*(p[1]-a[1])/(b[1]-a[1])+a[0] for a,b in zip(poly,poly[1:]+poly[:1]))%2==1
def area(p):return sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(p,p[1:]+p[:1]))/2
def cap(outer,holes):
 loops=[outer]+holes;p=sum(loops,[]);boundary=set();edges=set();off=0
 for l,h in enumerate(loops):
  for j in range(len(h)):
   a,b=off+j,off+(j+1)%len(h);edges.add(tuple(sorted((a,b))));boundary.add((a,b) if l==0 else (b,a))
  off+=len(h)
 def domain(q):return inside(outer,q) and not any(inside(h,q) for h in holes)
 pairs=sorted(((i,j) for i in range(len(p)) for j in range(i+1,len(p)) if (i,j) not in edges),key=lambda e:(math.dist(p[e[0]],p[e[1]])**2,*e))
 for i,j in pairs:
  a,b=p[i],p[j]
  if not domain(tuple((x+y)/2 for x,y in zip(a,b))):continue
  if any(k not in (i,j) and on(a,b,c) for k,c in enumerate(p)):continue
  if any(i not in e and j not in e and hit(a,b,p[e[0]],p[e[1]]) for e in edges):continue
  edges.add((i,j))
 adj=[[] for _ in p]
 for a,b in edges:adj[a].append(b);adj[b].append(a)
 for i,ns in enumerate(adj):ns.sort(key=lambda j:math.atan2(p[j][1]-p[i][1],p[j][0]-p[i][0]))
 seen=set();tris=[]
 for a,ns in enumerate(adj):
  for b in ns:
   if (a,b) in seen:continue
   f=[];x,y=a,b
   while True:
    assert (x,y) not in seen;seen.add((x,y));f.append(x);z=adj[y][(adj[y].index(x)-1)%len(adj[y])];x,y=y,z
    if (x,y)==(a,b):break
   if area([p[i] for i in f])<=E:continue
   if all((v,u) in boundary for u,v in zip(f,f[1:]+f[:1])):continue
   assert len(f)==3;tris.append(f)
 assert len(tris)==len(p)+2*len(holes)-2
 assert math.isclose(sum(area([p[i] for i in t]) for t in tris),area(outer)-sum(map(area,holes)),abs_tol=1e-9)
 es=Counter((a,b) for t in tris for a,b in zip(t,t[1:]+t[:1]));assert all(v==1 for v in es.values())
 assert all(es[e]==1 and es[e[::-1]]==0 for e in boundary)
 assert all(e in boundary or es[e[::-1]]==1 for e in es)
 return p,tris

def prism(outer,holes,length,rings,caps,p,t):
 n=len(p);v=[(length*i/(rings-1),*q) for i in range(rings) for q in p];f=[];off=0
 for l,h in enumerate([outer]+holes):
  m=len(h)
  for i in range(rings-1):
   for j in range(m):
    a=i*n+off+j;b=i*n+off+(j+1)%m;c=b+n;d=a+n
    f.extend([(a,b,c),(a,c,d)] if l==0 else [(a,c,b),(a,d,c)])
  off+=m
 if caps:
  for a,b,c in t:f.extend([(a,c,b),((rings-1)*n+a,(rings-1)*n+b,(rings-1)*n+c)])
 assert len(f)==2*(rings-1)*n+(2*(n+2*len(holes)-2) if caps else 0)
 es=Counter((a,b) for tri in f for a,b in zip(tri,tri[1:]+tri[:1]));assert all(x==1 for x in es.values())
 assert sum(e[::-1] not in es for e in es)==(0 if caps else 2*n)
 assert len(v)-len({tuple(sorted(e)) for e in es})+len(f)==(2-2*len(holes) if caps else 0)
 if caps:
  def triple(a,b,c):return a[0]*(b[1]*c[2]-b[2]*c[1])+a[1]*(b[2]*c[0]-b[0]*c[2])+a[2]*(b[0]*c[1]-b[1]*c[0])
  vol=sum(triple(v[a],v[b],v[c])/6 for a,b,c in f);assert math.isclose(vol,length*(area(outer)-sum(map(area,holes))),abs_tol=1e-8)
rng=random.Random(79)
for i in range(150):
 outer=[(-1.8,-1.4),(1.8,-1.4),(1.8,1.4),(-1.8,1.4)] if i%2 else [(-1.8,-1.4),(1.8,-1.4),(1.8,.25),(.7,.25),(.7,1.4),(-1.8,1.4)]
 holes=[]
 for j in range(i%3+1):
  cx,cy=[(-1.,-.55),(0.,-.55),(-.8,.65)][j];n=rng.randint(3,9);r=rng.uniform(.13,.28);rot=rng.uniform(0,math.tau)
  holes.append([(cx+r*math.cos(rot+k*math.tau/n),cy+r*.8*math.sin(rot+k*math.tau/n)) for k in range(n)])
 p,t=cap(outer,holes)
 for closed in (False,True):prism(outer,holes,rng.uniform(.5,2),rng.randint(2,5),closed,p,t)
print('[PASS] 300 multi-hole sweeps: constrained cap area, analytic volume, winding, Euler, open boundaries and counts')
