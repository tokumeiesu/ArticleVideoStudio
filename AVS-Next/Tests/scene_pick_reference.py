"""Independent comparison with the legacy orthographic barycentric selection; no native run."""
import random,math
r=random.Random(188)
for _ in range(5000):
    a=[r.uniform(-2,2) for _ in range(3)]; b=[r.uniform(-2,2) for _ in range(3)]; c=[r.uniform(-2,2) for _ in range(3)]
    yaw,pitch=[r.uniform(-math.pi,math.pi) for _ in range(2)]
    def project(p):
        x=math.cos(yaw)*p[0]+math.sin(yaw)*p[2]; z=-math.sin(yaw)*p[0]+math.cos(yaw)*p[2]
        y=math.cos(pitch)*p[1]-math.sin(pitch)*z; z=math.sin(pitch)*p[1]+math.cos(pitch)*z
        return [.5+x*92/960,.5-y*92/540,z]
    q=[project(p) for p in (a,b,c)];u,v=sorted([r.random(),r.random()]);u,v=u,v-u
    p=[a[k]+u*(b[k]-a[k])+v*(c[k]-a[k]) for k in range(3)]; s=project(p)
    e=[q[1][k]-q[0][k] for k in range(3)];f=[q[2][k]-q[0][k] for k in range(3)];w=[s[k]-q[0][k] for k in range(3)]
    det=e[0]*f[1]-e[1]*f[0]
    if abs(det)<1e-12: continue
    x=(w[0]*f[1]-w[1]*f[0])/det;y=(e[0]*w[1]-e[1]*w[0])/det
    assert abs(x-u)<1e-7 and abs(y-v)<1e-7
    assert abs(q[0][2]+x*e[2]+y*f[2]-s[2])<1e-7
print('[PASS] 5000 independent scene projection/pick cases')
