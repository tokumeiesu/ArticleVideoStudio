"""Independent numerical reference; not shader, Dart or Rust execution."""
import numpy as np, struct
rng=np.random.default_rng(47)
unit=lambda v:v/np.linalg.norm(v)
for i in range(2000):
    rot,_=np.linalg.qr(rng.normal(size=(3,3)))
    if np.linalg.det(rot)<0:rot[:,2]*=-1
    # Nonuniformly scaled tangent derivatives, including mirrored UVs.
    t,b=rot[:,0]*rng.uniform(.25,1.5),rot[:,1]*rng.uniform(.25,1.5)
    if i%2:b=-b
    n=rot[:,2];uv=rng.uniform(-1,1,(2,2))
    while abs(np.linalg.det(uv))<.01:uv=rng.uniform(-1,1,(2,2))
    e=uv@np.stack((t,b));rec=np.linalg.solve(uv,e)
    assert np.allclose(rec,[t,b]);T=unit(rec[0]);sign=np.sign(np.dot(np.cross(n,T),rec[1]));B=np.cross(n,T)*sign
    assert np.allclose(B,unit(b));assert abs(T@n)<1e-12
    x=rng.normal(size=3);x[2]=abs(x[2]);q=unit(x);strength=rng.uniform(0,2)
    a=unit(T*q[0]*strength+B*q[1]*strength+n*q[2]);assert abs(np.linalg.norm(a)-1)<1e-12
    assert np.allclose(np.array([T,B,n])@a,unit(q*np.array([strength,strength,1])))
# Neutral map and bump gradient directions (image rows downward, V upward).
def encode(v):return np.clip(np.floor(128+127*v+.5),0,255).astype(int)
assert tuple(encode(np.array([0,0,1])))==(128,128,255)
assert encode(unit(np.array([-.04,0,1])))[0]<128
assert encode(unit(np.array([0,.04,1])))[1]>128
assert len(struct.pack('<24f',*([0]*20+[1.5,0,0,0])))==96
print('[PASS] 2000 independent tangent frame / handedness / strength cases, neutral and height gradients, 96-byte uniform (reference only)')
