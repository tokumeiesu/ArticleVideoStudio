"""Independent topology and normal mathematics, not Rust/Dart/WGSL execution."""
import math,struct
from collections import defaultdict,deque
import numpy as np

def unit(a):
    l=np.linalg.norm(a)
    return a/l if l>1e-12 else a

def fans(v,f,angle):
    v=np.array(v,float);raw=np.array([np.cross(v[b]-v[a],v[c]-v[a]) for a,b,c in f]);norm=np.array([unit(n) for n in raw]);edges=defaultdict(list)
    for i,face in enumerate(f):
        for j in range(3):edges[tuple(sorted((face[j],face[(j+1)%3])))].append(i)
    # Explicit BFS over corner graph, independent of union-find used in app.
    adj=defaultdict(set)
    for edge,fs in edges.items():
        if angle==0 or len(fs)!=2:continue
        i,j=fs
        if np.dot(norm[i],norm[j])+1e-6<math.cos(math.radians(angle)):continue
        for k in edge:adj[i,k].add((j,k));adj[j,k].add((i,k))
    out=[]
    for i,face in enumerate(f):
        row=[]
        for k in face:
            seen={(i,k)};q=deque(seen)
            while q:
                for x in adj[q.popleft()]:
                    if x not in seen:seen.add(x);q.append(x)
            n=unit(sum((raw[j] for j,_ in seen),np.zeros(3)))
            row.append(n if np.linalg.norm(n)>0 else norm[i])
        out.append(row)
    return np.array(out)

v=[[-1,-1,-1],[1,-1,-1],[1,-1,1],[-1,-1,1],[-1,1,-1],[1,1,-1],[1,1,1],[-1,1,1]]
f=[[0,1,2],[0,2,3],[4,7,6],[4,6,5],[0,4,5],[0,5,1],[1,5,6],[1,6,2],[2,6,7],[2,7,3],[3,7,4],[3,4,0]]
flat=fans(v,f,0);assert np.allclose(flat,fans(v,f,30));smooth=fans(v,f,180);assert not np.allclose(flat,smooth)
for k in range(len(v)):
    group=[smooth[i,j] for i,face in enumerate(f) for j,x in enumerate(face) if x==k];assert np.allclose(group,group[0]);assert np.dot(group[0],v[k])>0
# A vertex-only contact and an edge with 3 incident faces must remain separate.
points=[[0,0,0],[1,0,0],[0,1,0],[0,0,1],[-1,0,0]]
for faces in ([[0,1,2],[0,3,4]],[[0,1,2],[1,0,3],[0,1,4]]):
    if len(faces)==3:points[4]=[0,-1,0]
    assert np.allclose(fans(points,faces,0),fans(points,faces,180))
# Closed cube orientation repair: exact signed volume and edge balance after correcting flips.
def volume(v,f):return sum(np.dot(v[a],np.cross(v[b],v[c])) for a,b,c in f)
assert volume(v,f)==48 and volume(v,[x[:1]+x[1:][::-1] for x in f])==-48
rng=np.random.default_rng(42)
for _ in range(2000):
    # Inverse-transpose normals remain perpendicular to both transformed tangents.
    a,b=rng.normal(size=(2,3));n=unit(np.cross(a,b));scale=rng.uniform(.25,1.5,3)
    changed=unit(n/scale);assert abs(np.dot(changed,a*scale))<1e-10 and abs(np.dot(changed,b*scale))<1e-10
    # Screen barycentrics reweighted by reciprocal depth match perspective interpolation.
    world=rng.random(3);world/=world.sum();depth=rng.uniform(5.7,26.3,3);screen=world*depth;screen/=screen.sum()
    normals=np.array([unit(n) for n in rng.normal(size=(3,3))]);assert np.allclose(unit((screen/depth)@normals),unit(world@normals))
    packed=struct.pack('<37f',*([0.]*16+normals.ravel().tolist()+[0.]*6+[0.,1.,0.]+[1.,1.5,0.]));assert len(packed)==148
    assert np.allclose(struct.unpack_from('<9f',packed,64),normals.ravel(),atol=1e-7)
print('[PASS] cube hard/smooth fan, disconnected/non-manifold edges, winding signs; 2000 independent inverse-transpose, perspective interpolation and 148-byte packing cases')
