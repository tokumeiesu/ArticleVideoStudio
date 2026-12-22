"""Python model of plane partition and shared-edge repair, compared to independent
2D footprint clipping and analytic extrusion volume. Not execution of Dart."""
import math,random,collections
E=1e-8
R=random.Random(88)
V=[(-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1),(-1,1,-1),(1,1,-1),(1,1,1),(-1,1,1)]
F=[(0,1,2),(0,2,3),(4,7,6),(4,6,5),(0,4,5),(0,5,1),(1,5,6),(1,6,2),(2,6,7),(2,7,3),(3,7,4),(3,4,0)]
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def mix(a,b,t):return tuple(x+(y-x)*t for x,y in zip(a,b))
def unit(a):return tuple(x/math.sqrt(dot(a,a)) for x in a)
def planes(v,f):
 out=[]
 for a,b,c in f:
  n=unit(cross(sub(v[b],v[a]),sub(v[c],v[a])));h=dot(n,v[a]);assert all(dot(n,p)<=h+E for p in v)
  if not any(dot(n,m)>1-1e-10 and abs(h-k)<E for m,k in out):out.append((n,h))
 return out
def split(poly,plane):
 n,h=plane;ds=[dot(n,p)-h for p in poly];i=[];o=[]
 if max(ds)<=E:return poly,o
 if min(ds)>=-E:return i,poly
 for j,p in enumerate(poly):
  k=(j+1)%len(poly);x,y=ds[j],ds[k]
  if x<=E:i.append(p)
  if x>=-E:o.append(p)
  if (x< -E and y>E) or (x>E and y< -E):
   q=mix(p,poly[k],x/(x-y));i.append(q);o.append(q)
 return i,o
def partition(a,af,b,bf,op):
 polys=[]
 for v,f,cutters,operand in [(a,af,planes(b,bf),False),(b,bf,planes(a,af),True)]:
  inside=op=='intersection' or operand and op=='difference'
  for face in f:
   p=[v[i] for i in face]
   for plane in cutters:
    if len(p)<3:break
    p,o=split(p,plane)
    if not inside and len(o)>=3:polys.append(o)
   if inside and len(p)>=3:polys.append(p[::-1] if operand and op=='difference' else p)
 verts=[];loops=[]
 def id(p):
  for i,q in enumerate(verts):
   if math.dist(p,q)<=E:return i
  verts.append(p);return len(verts)-1
 for p in polys:loops.append([id(q) for q in p])
 faces=[];candidate_count=len(verts)
 for ids in loops:
  ring=[]
  for j,x in enumerate(ids):
   y=ids[(j+1)%len(ids)];p,q=verts[x],verts[y];d=sub(q,p);length=dot(d,d);assert length>E*E
   ring.append(x);cuts=[]
   for k,z in enumerate(verts[:candidate_count]):
    if k in (x,y):continue
    t=dot(sub(z,p),d)/length
    if E<t<1-E and math.dist(z,mix(p,q,t))<=E:cuts.append((t,k))
   ring.extend(k for t,k in sorted(cuts))
  assert len(ring)==len(set(ring))
  # Independent center fan validates oriented, stitched polygon boundary.
  center=tuple(sum(verts[k][a] for k in ring)/len(ring) for a in range(3));c=len(verts);verts.append(center)
  for j,x in enumerate(ring):faces.append((c,x,ring[(j+1)%len(ring)]))
 edges=collections.defaultdict(list)
 for a,b,c in faces:
  assert math.dist(cross(sub(verts[b],verts[a]),sub(verts[c],verts[a])),(0,0,0))>1e-10
  for x,y in [(a,b),(b,c),(c,a)]:edges[tuple(sorted((x,y)))].append(x<y)
 assert all(sorted(e)==[False,True] for e in edges.values())
 return sum(dot(verts[a],cross(verts[b],verts[c]))/6 for a,b,c in faces)
# Reference: independently clip the rotated XY footprint against four lines,
# then multiply its shoelace area by the overlapping Z interval.
def footprint_area(p):
 for axis,sign in [(0,1),(0,-1),(1,1),(1,-1)]:
  out=[]
  for j,a in enumerate(p):
   b=p[(j+1)%len(p)];x=1-sign*a[axis];y=1-sign*b[axis]
   if x>=0:out.append(a)
   if (x>0 and y<0) or (x<0 and y>0):out.append(mix(a,b,x/(x-y)))
  p=out
 return abs(sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(p,p[1:]+p[:1])))/2
for i in range(100):
 s=R.uniform(.35,1.25);dx,dy,dz=(R.uniform(-1.7,1.7),R.uniform(-.8,.8),R.uniform(-.8,.8));angle=R.uniform(.07,1.4);c=math.cos(angle);t=math.sin(angle)
 def tr(p):x,y,z=p;return (s*(c*x-t*y)+dx,s*(t*x+c*y)+dy,s*z+dz)
 b=list(map(tr,V));area=footprint_area([tr(p)[:2] for p in [(-1,-1,0),(1,-1,0),(1,1,0),(-1,1,0)]]);overlap=area*max(0,min(1,dz+s)-max(-1,dz-s));vb=8*s**3
 for op,expected in [('union',8+vb-overlap),('difference',8-overlap),('intersection',overlap)]:
  actual=partition(V,F,b,F,op);assert abs(actual-expected)<1e-7,(i,op,actual,expected)
print('[PASS] 100 rotated/translated/scaled box pairs, 300 CSG volumes vs footprint area, oriented closed edges')
# A tetrahedron protrudes through x=1 only; the removed tetrahedron is a
# similar solid of linear ratio (tip-1)/(tip-base). No coplanar supports.
tf=[(0,2,1),(0,1,3),(0,3,2),(1,2,3)]
for i in range(40):
 x=R.uniform(.05,.5);height=R.uniform(1.05-x,1.7-x);w=R.uniform(.2,.7)
 # positively oriented coordinate order: x, y, z.
 b=[(x,-.35,-.35),(x+height,-.35,-.35),(x,-.35+w,-.35),(x,-.35,-.35+w)]
 vb=height*w*w/6;overlap=vb*(1-((x+height-1)/height)**3)
 for op,expected in [('union',8+vb-overlap),('difference',8-overlap),('intersection',overlap)]:
  actual=partition(V,F,b,tf,op);assert abs(actual-expected)<1e-7,(i,op,actual,expected)
print('[PASS] 40 box/tetrahedron pairs, 120 CSG volumes vs similar-tetrahedron formula')
