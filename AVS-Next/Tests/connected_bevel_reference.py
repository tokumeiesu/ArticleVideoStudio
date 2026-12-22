"""Independent half-space reference, not Dart execution."""
import itertools, math, random, collections

def dot(a,b):return sum(x*y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def mul(a,t):return tuple(x*t for x in a)
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm2(a):return dot(a,a)
def planes(xyz,chosen,n,d):
 axes=[tuple(float(i==j) for i in range(3)) for j in range(3)]
 base=[(mul(a,s),xyz[i]) for i,a in enumerate(axes) for s in (-1,1)];cuts=[]
 for i,j,s,t in chosen:
  for k in range(1,n+1):
   phi=k*math.pi/2/(n+1);c,b=math.cos(phi),math.sin(phi);r=d/(math.sqrt(2)-1)
   cuts.append((add(mul(axes[i],s*c),mul(axes[j],t*b)),c*(xyz[i]-r)+b*(xyz[j]-r)+r))
 return base,cuts

def vertices(ps):
 out=[]
 for (a,x),(b,y),(c,z) in itertools.combinations(ps,3):
  det=dot(a,cross(b,c))
  if abs(det)<1e-9:continue
  p=mul(add(add(mul(cross(b,c),x),mul(cross(c,a),y)),mul(cross(a,b),z)),1/det)
  if all(dot(n,p)<=h+1e-8 for n,h in ps) and not any(norm2(sub(p,q))<1e-14 for q in out):out.append(p)
 return out

def box(x,y,z):return [(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)],[[0,3,2,1],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]
def clip(p,faces,n,h):
 eps=1e-8;p=list(p);cache={};out=[];rim={};paired=set()
 def dist(i):return dot(p[i],n)-h
 if not any(dist(i)>eps for f in faces for i in f):return p,faces
 for f in faces:
  if not any(dist(i)<-eps for i in f):continue
  q=[]
  for a,b in zip(f,f[1:]+f[:1]):
   da,db=dist(a),dist(b)
   if da<=eps:q.append(a)
   if (da< -eps and db>eps) or (da>eps and db< -eps):
    k=tuple(sorted((a,b)))
    if k not in cache:cache[k]=len(p);p.append(add(p[a],mul(sub(p[b],p[a]),da/(da-db))))
    q.append(cache[k])
  assert len(q)>=3
  for a,b in zip(q,q[1:]+q[:1]):
   if abs(dist(a))>eps or abs(dist(b))>eps:continue
   k=tuple(sorted((a,b)))
   if k in rim:assert rim.pop(k)==(b,a);paired.add(k)
   else:assert k not in paired;rim[k]=(a,b)
  out.append(q)
 nxt={b:a for a,b in rim.values()};assert len(nxt)==len(rim)>=3
 start=min(nxt);loop=[start];i=nxt[start]
 while i!=start:loop.append(i);i=nxt[i];assert len(loop)<=len(nxt)
 assert len(loop)==len(nxt);out.append(loop);return p,out

def check(p,f,ref):
 used={i for face in f for i in face};edges=collections.defaultdict(list);vol=0
 for face in f:
  for a,b in zip(face,face[1:]+face[:1]):edges[tuple(sorted((a,b)))].append((a,b))
  for j in range(1,len(face)-1):vol+=dot(p[face[0]],cross(p[face[j]],p[face[j+1]]))/6
  assert any(all(norm2(cross(sub(p[face[(a+j)%len(face)]],p[face[a]]),sub(p[face[(a+j+1)%len(face)]],p[face[a]])))>1e-12 for j in range(1,len(face)-1)) for a in range(len(face))),face
 assert vol>0 and all(len(h)==2 and h[0]==h[1][::-1] for h in edges.values())
 assert len(used)-len(edges)+len(f)==2
 assert len(used)==len(ref),(len(used),len(ref))
 assert all(any(norm2(sub(p[i],q))<1e-12 for q in ref) for i in used)
 return vol
r=random.Random(72);count=0
all_edges=[(i,j,s,t) for i,j in itertools.combinations(range(3),2) for s,t in itertools.product((-1,1),repeat=2)]
for case in range(5):
 xyz=[r.uniform(.75,1.8) for _ in range(3)];depth=r.uniform(.16,.3)
 for n in range(1,9):
  for chosen in [[(0,1,-1,-1)],[(0,1,-1,-1),(0,2,-1,-1)],[(0,1,-1,-1),(0,2,-1,-1),(1,2,-1,-1)]]:
   base,cuts=planes(xyz,chosen,n,depth);p,f=box(*xyz)
   for a,h in cuts:p,f=clip(p,f,a,h)
   assert check(p,f,vertices(base+cuts))<8*math.prod(xyz);count+=1
for n in (1,2,3):
 xyz=[1.,1.,1.];base,cuts=planes(xyz,all_edges,n,.3);p,f=box(*xyz)
 for a,h in cuts:p,f=clip(p,f,a,h)
 vol=check(p,f,vertices(base+cuts));print('all edges',n,'faces',len(f),'volume',vol);count+=1
print(f'[PASS] {count} connected/segmented bevel cases: independent triple-plane intersections, winding, Euler, fan area')
