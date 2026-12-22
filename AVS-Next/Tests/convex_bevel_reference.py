"""Independent convex clipping reference; not execution of Flutter source."""
import math,random,collections

def dot(a,b):return sum(x*y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def unit(a):return tuple(x/math.sqrt(dot(a,a)) for x in a)
def box(x,y,z):
 p=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
 return p,[[0,3,2,1],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]
def clip(p,faces,n,level):
 p=list(p);cache={};out=[];rim={}
 for face in faces:
  poly=[]
  for a,b in zip(face,face[1:]+face[:1]):
   da,db=dot(p[a],n)-level,dot(p[b],n)-level
   if da<0:poly.append(a)
   if (da<0)!=(db<0):
    k=tuple(sorted((a,b)))
    if k not in cache:
     cache[k]=len(p);t=da/(da-db);p.append(tuple(x+(y-x)*t for x,y in zip(p[a],p[b])))
    poly.append(cache[k])
  assert len(poly)>=3
  for a,b in zip(poly,poly[1:]+poly[:1]):
   if a in cache.values() and b in cache.values(): assert b not in rim;rim[b]=a
  out.append(poly)
 start=min(rim);cap=[start];j=rim[start]
 while j!=start:cap.append(j);j=rim[j];assert len(cap)<=len(rim)
 assert len(cap)==len(cache)
 assert dot(cross(sub(p[cap[1]],p[cap[0]]),sub(p[cap[2]],p[cap[0]])),n)>0
 out.append(cap);return p,out

def check(p,f,expected):
 edges=collections.defaultdict(list);vertices=set();volume=0;triangles=0
 for face in f:
  vertices.update(face)
  for a,b in zip(face,face[1:]+face[:1]):edges[tuple(sorted((a,b)))].append((a,b))
  for i in range(1,len(face)-1):
   a,b,c=(p[j] for j in (face[0],face[i],face[i+1]));assert dot(cross(sub(b,a),sub(c,a)),cross(sub(b,a),sub(c,a)))>1e-12
   volume+=dot(a,cross(b,c))/6;triangles+=1
 assert all(len(h)==2 and h[0]==h[1][::-1] for h in edges.values())
 assert len(vertices)-len(edges)+len(f)==2
 assert math.isclose(volume,expected,rel_tol=1e-10,abs_tol=1e-10),(volume,expected)
 return len(vertices),triangles
r=random.Random(71)
for _ in range(250):
 x,y,z=(r.uniform(.5,2) for _ in range(3));width=r.uniform(.015,.2);weight=r.uniform(.1,1);d=width*weight;volume=8*x*y*z
 p,f=box(x,y,z)
 n=unit((1,1,1));a,b=clip(p,f,n,dot(p[6],n)-d);assert check(a,b,volume-(math.sqrt(3)*d)**3/6)==(10,16)
 n=unit((0,1,1));a,b=clip(p,f,n,dot(p[6],n)-d);assert check(a,b,volume-(math.sqrt(2)*d)**2*x)==(10,16)
 # Disjoint cuts on opposite corners, using the original supports.
 n=unit((1,1,1));a,b=clip(p,f,n,dot(p[6],n)-d);n=unit((-1,-1,-1));a,b=clip(a,b,n,dot(p[0],n)-d);assert check(a,b,volume-2*(math.sqrt(3)*d)**3/6)==(12,20)
print('[PASS] 750 independent weighted-depth convex clipping references (volume, winding, Euler, counts)')
