"""Independent geometry check, not native renderer execution."""
import math,itertools
from pathlib import Path
import re,ast
# Extract literal vertices and triangles from the Rust source, so checks catch accidental winding changes.
s=(Path(__file__).resolve().parents[1]/'Core/avs_core/src/mesh.rs').read_text()
s=s.split('fn geometry(p:Primitive)',1)[1].split('fn rotate(',1)[0]
base=ast.literal_eval(re.search(r'let mut v=vec!(\[.*?\]);',s).group(1))
faces=ast.literal_eval(re.search(r'let mut f=vec!(\[.*?\]);',s).group(1))
extra=ast.literal_eval(re.search(r'v.extend\((\[.*?\])\);',s).group(1))
tri= [ast.literal_eval(x) for x in re.findall(r'f.extend\((\[.*?\])\);',s)]
# Vertex v.push for pyramid.
apex=ast.literal_eval(re.search(r'v.push\((\[.*?\])\);',s).group(1))
def sub(a,b):return [x-y for x,y in zip(a,b)]
def cross(a,b):return [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def transform(v,rot,scale):
 x,y,z=[a*b for a,b in zip(v,scale)];a,b,c=map(math.radians,rot)
 y,z=y*math.cos(a)-z*math.sin(a),y*math.sin(a)+z*math.cos(a)
 x,z=x*math.cos(b)+z*math.sin(b),-x*math.sin(b)+z*math.cos(b)
 return [x*math.cos(c)-y*math.sin(c),x*math.sin(c)+y*math.cos(c),z]
count=0
for vertices,fs in [(base+extra,faces+tri[0]),(base+[apex],faces+tri[1])]:
 edges={}
 for f in fs:
  for a,b in zip(f,f[1:]+f[:1]):edges[a,b]=edges.get((a,b),0)+1
 assert all(n==1 and edges.get((b,a))==1 for (a,b),n in edges.items())
 for rot in itertools.product([-90,0,35,90],repeat=3):
  for scale in [(1,1,1),(.25,1.5,.5),(1.5,.25,1.5)]:
   v=[transform(p,rot,scale) for p in vertices];center=[sum(p[i] for p in v)/len(v) for i in range(3)]
   for i,j,k in fs:
    a,b,c=v[i],v[j],v[k];n=cross(sub(b,a),sub(c,a));assert dot(n,sub(a,center))>0
    count+=1
   assert all(abs(p[0]*92)<480 and abs(p[1]*92)<270 for p in v)
print(f'[PASS] independent mesh winding and projected bounds: {count} transformed faces; both meshes closed')

# Independent single-triangle extrusion topology check, every face of both presets.
# Does not execute Dart's extrusion implementation or Rust's rasterizer.
def check_closed(fs):
 directed={}
 for f in fs:
  for a,b in zip(f,f[1:]+f[:1]):directed[a,b]=directed.get((a,b),0)+1
 assert all(n==1 and directed.get((b,a))==1 for (a,b),n in directed.items())
def volume(v,f):return sum(dot(v[a],cross(v[b],v[c]))/6 for a,b,c in f)
checks=0
for vertices,fs in [(base+extra,faces+tri[0]),(base+[apex],faces+tri[1])]:
 for face_index,old in enumerate(fs):
  a,b,c=[vertices[i] for i in old];normal=cross(sub(b,a),sub(c,a));length=math.sqrt(dot(normal,normal))
  for distance in [.1,.25,.5]:
   v=vertices+[[vertices[i][j]+normal[j]/length*distance for j in range(3)] for i in old]
   cap=list(range(len(vertices),len(vertices)+3));f=[list(t) for t in fs];f[face_index]=cap
   for i in range(3):
    j=(i+1)%3;f.extend([[old[i],old[j],cap[j]],[old[i],cap[j],cap[i]]])
   assert len(v)==len(vertices)+3 and len(f)==len(fs)+6
   check_closed(f)
   assert all(dot(cross(sub(v[b],v[a]),sub(v[c],v[a])),cross(sub(v[b],v[a]),sub(v[c],v[a])))>1e-12 for a,b,c in f)
   assert math.isclose(volume(v,f)-volume(vertices,fs),length/2*distance,rel_tol=1e-9,abs_tol=1e-9)
   checks+=1
print(f'[PASS] independent extrusion topology, winding, nondegenerate triangles and volume: {checks} cases')
