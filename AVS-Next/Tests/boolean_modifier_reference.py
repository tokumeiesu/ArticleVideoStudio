"""Independent reference with ear clipping, face-corner UV provenance and a JSON
snapshot roundtrip. Does not execute the Rust/Dart implementation."""
import math, random, json, collections
from convex_boolean_reference import V,F,dot,sub,cross,mix,unit,planes,footprint_area,E

def evaluate(a,b,mode):
 v=a['vertices'];f=a['faces'];w=b['vertices'];g=b['faces'];polys=[]
 # clipping with a different half-space traversal; UV interpolation at each intersection
 for vertices,faces,uv,slots,cuts,inside,flip in [(v,f,a['uv'],a['slots'],planes(w,g),mode==2,False),(w,g,b['uv'],[b['material']]*len(g),planes(v,f),mode!=0,mode==1)]:
  for i,face in enumerate(faces):
   poly=[(vertices[k],uv[3*i+j]) for j,k in enumerate(face)]
   for n,h in cuts:
    if len(poly)<3:break
    ds=[dot(n,p)-h for p,_ in poly];inner=[];outer=[]
    if max(ds)<=E:continue
    if min(ds)>=-E:outer=poly
    else:
     for j,(p,t) in enumerate(poly):
      k=(j+1)%len(poly);q,s=poly[k];x,y=ds[j],ds[k]
      if x<=E:inner.append((p,t))
      if x>=-E:outer.append((p,t))
      if min(x,y)<-E and max(x,y)>E:
       c=(mix(p,q,x/(x-y)),mix(t,s,x/(x-y)));inner.append(c);outer.append(c)
    if not inside and len(outer)>=3:polys.append((outer,slots[i]))
    poly=inner
   if inside and len(poly)>=3:polys.append((poly[::-1] if flip else poly,slots[i]))
 verts=[];loops=[]
 for poly,slot in polys:
  ids=[]
  for p,t in poly:
   i=next((i for i,q in enumerate(verts) if math.dist(p,q)<=E),None)
   if i is None:i=len(verts);verts.append(p)
   ids.append(i)
  assert len(ids)==len(set(ids));loops.append(ids)
 tris=[];out_uv=[];materials=[];groups=[]
 for (poly,slot),ids in zip(polys,loops):
  ring=[];coords={}
  for j,x in enumerate(ids):
   k=(j+1)%len(ids);y=ids[k];p,q=verts[x],verts[y];d=sub(q,p);ll=dot(d,d);ring.append(x);coords[x]=poly[j][1];cuts=[]
   for z,r in enumerate(verts):
    if z in (x,y):continue
    t=dot(sub(r,p),d)/ll
    if E<t<1-E and math.dist(r,mix(p,q,t))<=E:cuts.append((t,z))
   for t,z in sorted(cuts):ring.append(z);coords[z]=mix(poly[j][1],poly[k][1],t)
  assert len(ring)==len(set(ring))
  o=verts[ring[0]];u=unit(sub(verts[ring[1]],o));n=unit(tuple(sum(cross(sub(poly[j][0],o),sub(poly[(j+1)%len(poly)][0],o))[k] for j in range(len(poly))) for k in range(3)));w=cross(n,u)
  def at(i):p=sub(verts[i],o);return dot(p,u),dot(p,w)
  def turn(a,b,c):x,y=at(a);s,t=at(b);j,k=at(c);return (s-x)*(k-y)-(t-y)*(j-x)
  group=[]
  def emit(t):
   assert turn(*t)>1e-9
   assert dot(cross(sub(verts[t[1]],verts[t[0]]),sub(verts[t[2]],verts[t[0]])),cross(sub(verts[t[1]],verts[t[0]]),sub(verts[t[2]],verts[t[0]])))>1e-12
   group.append(len(tris));tris.append(t);out_uv.extend(coords[k] for k in t);materials.append(slot)
  while len(ring)>3:
   for j,b in enumerate(ring):
    a,c=ring[j-1],ring[(j+1)%len(ring)]
    if turn(a,b,c)>1e-9 and not any(min(turn(a,b,k),turn(b,c,k),turn(c,a,k))>=-1e-9 for k in ring if k not in (a,b,c)):
     emit((a,b,c));ring.pop(j);break
   else:raise ValueError('ear clipping rejected')
  emit(tuple(ring));groups.append(group)
 edges=collections.defaultdict(list)
 for t in tris:
  for x,y in zip(t,t[1:]+t[:1]):edges[tuple(sorted((x,y)))].append(x<y)
 assert all(sorted(e)==[False,True] for e in edges.values())
 assert sorted(i for g in groups for i in g)==list(range(len(tris)))
 # Affine per-material UV test: the new corners must retain the source chart.
 for i,t in enumerate(tris):
  for j,k in enumerate(t):
   x,y,z=verts[k];uv=out_uv[3*i+j];expected=(x*.2+.5,y*.3+.5) if materials[i]==0 else (z*.1+.4,x*.15+.3)
   assert math.dist(uv,expected)<1e-9
 return sum(dot(verts[a],cross(verts[b],verts[c]))/6 for a,b,c in tris)

r=random.Random(89);a={'vertices':V,'faces':F,'uv':[(V[k][0]*.2+.5,V[k][1]*.3+.5) for t in F for k in t],'slots':[0]*len(F)}
base=json.dumps(a);count=0
for i in range(60):
 s=r.uniform(.6,.86);dx=r.uniform(.45,.9);dy=r.uniform(.15,.45);dz=r.uniform(.12,.35);ang=r.uniform(.12,.5);c=math.cos(ang);t=math.sin(ang)
 def tr(p):x,y,z=p;return s*(c*x-t*y)+dx,s*(t*x+c*y)+dy,s*z+dz
 w=list(map(tr,V));b={'vertices':w,'faces':F,'uv':[(w[k][2]*.1+.4,w[k][0]*.15+.3) for t in F for k in t],'material':1};snapshot=json.loads(json.dumps(b));overlap=footprint_area([tr(p)[:2] for p in [(-1,-1,0),(1,-1,0),(1,1,0),(-1,1,0)]])*max(0,min(1,dz+s)-max(-1,dz-s))
 for mode,expected in enumerate([8+8*s**3-overlap,8-overlap,overlap]):
  actual=evaluate(a,snapshot,mode);assert abs(actual-expected)<1e-7,(i,mode,actual,expected);count+=1
 assert json.dumps(a)==base and json.dumps(b)==json.dumps(snapshot)
print(f'[PASS] {count} serialized snapshot CSG cases; ear clipping, volume, UV, material, closed edges, source nonmutation')
