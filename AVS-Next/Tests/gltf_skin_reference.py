"""Independent glTF skin accessor/transform reference, not Dart execution."""
import numpy as np
from scipy.spatial.transform import Rotation
import struct

rng=np.random.default_rng(101)

def quat(angles,order):
    q=np.array([0.,0.,0.,1.])
    for axis in order:
        r=np.zeros(4);a=np.deg2rad(angles[axis])/2;r[axis]=np.sin(a);r[3]=np.cos(a)
        q=np.r_[q[3]*r[:3]+r[3]*q[:3]+np.cross(q[:3],r[:3]),q[3]*r[3]-q[:3]@r[:3]]
    return q/np.linalg.norm(q)

def trs(t,r,s):
    m=np.eye(4);m[:3,:3]=r@np.diag(s);m[:3,3]=t;return m

vertices=0;seams=0;max_error=0
for trial in range(300):
    n=int(rng.integers(2,20));parents=[-1]+[int(rng.integers(-1,i)) for i in range(1,n)]
    locals=rng.uniform(-.35,.35,(n,3));angles=rng.uniform(-180,180,(n,3));object_angles=rng.uniform(-180,180,3);scale=rng.uniform(.25,1.5,3)
    # Unordered, noncontiguous stable IDs; ordinals distinct from node IDs.
    ids=rng.choice(np.arange(1,5000),n,replace=False);order=rng.permutation(n);ordinal={ids[j]:i for i,j in enumerate(order)}
    rest=[];posed=[];gl=[]
    obj=trs(np.zeros(3),Rotation.from_euler('xyz',object_angles,degrees=True).as_matrix(),scale)
    gl_obj=trs(np.zeros(3),Rotation.from_quat(quat(object_angles,[2,1,0])).as_matrix(),scale)
    np.testing.assert_allclose(gl_obj,obj,atol=1e-12)
    for i in range(n):
        par=parents[i];rest.append(locals[i]+(rest[par] if par>=0 else 0))
        a=angles[i];m=trs(locals[i],Rotation.from_euler('zxy',a[[2,0,1]],degrees=True).as_matrix(),np.ones(3))
        posed.append((posed[par] if par>=0 else np.eye(4))@m)
        g=trs(locals[i],Rotation.from_quat(quat(a,[1,0,2])).as_matrix(),np.ones(3))
        gl.append((gl[par] if par>=0 else gl_obj)@g)
    ibm=[]
    for j in order:
        m=np.eye(4);m[:3,3]=-rest[j];raw=struct.pack('<16f',*m.flatten(order='F'));ibm.append(np.array(struct.unpack('<16f',raw)).reshape(4,4,order='F'))
    p=rng.uniform(-1,1,(8,3));rows=[];expected=[]
    for v in p:
        ji=rng.choice(n,min(n,4),replace=False);w=rng.dirichlet(np.ones(len(ji)));rows.append((ji,w))
        expected.append((obj@sum(wt*(posed[j]@np.r_[v-rest[j],1]) for j,wt in zip(ji,w)))[:3])
    # UV expansion repeats source vertex weights, even across material primitives.
    expanded=list(range(8))+list(rng.integers(0,8,8));seen={}
    for ix in expanded:
        ji,w=rows[ix];joints=[ordinal[ids[j]] for j in ji];padding=4-len(ji)
        jb=struct.pack('<4H',*(joints+[0]*padding));wb=struct.pack('<4f',*list(w/w.sum()),*[0]*padding)
        if ix in seen: assert seen[ix]==(jb,wb);seams+=1
        seen[ix]=(jb,wb)
        jo=struct.unpack('<4H',jb);ww=struct.unpack('<4f',wb);assert abs(sum(ww)-1)<2e-7
        v=np.r_[np.array(p[ix],dtype=np.float32),1];out=sum(wt*(gl[order[j]]@ibm[j]@v) for j,wt in zip(jo,ww))[:3]
        err=np.max(np.abs(out-expected[ix]));max_error=max(max_error,err);assert err<2e-6;vertices+=1
print(f'PASS: 300 hierarchies, {vertices} exported vertices, {seams} seam duplicates, max position error {max_error:.3g}')
