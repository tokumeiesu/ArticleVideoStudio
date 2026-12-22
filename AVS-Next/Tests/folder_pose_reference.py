"""Independent math oracle for Foundation05.39 Pose.Compose, not a Rust runtime test."""
import math,random
rng=random.Random(159)
def compose(p,q):
 x,y,a,s,o=p;u,v,b,t,z=q;c=math.cos(a);d=math.sin(a)
 return (x+s*(u*c-v*d),y+s*(u*d+v*c),a+b,s*t,o*z)
def matrix(p):
 x,y,a,s,o=p;c=math.cos(a);d=math.sin(a)
 return ((s*c,-s*d,x),(s*d,s*c,y),(0,0,1))
def mm(a,b):return tuple(tuple(sum(a[i][k]*b[k][j] for k in range(3)) for j in range(3)) for i in range(3))
def near(a,b):return math.isclose(a,b,rel_tol=1e-9,abs_tol=1e-9)
for i in range(5000):
 chain=[(rng.uniform(-1,1),rng.uniform(-1,1),rng.uniform(-math.pi,math.pi),rng.uniform(.3,3),rng.random()) for _ in range(rng.randint(1,5))]
 pose=(0,0,0,1,1);m=matrix(pose)
 for q in chain:pose=compose(pose,q);m=mm(m,matrix(q))
 assert all(near(a,b) for r,s in zip(matrix(pose),m) for a,b in zip(r,s))
 x,y=rng.uniform(-4,4)*16/9,rng.uniform(-4,4);w=compose(pose,(x,y,0,1,1));dx=(w[0]-pose[0])/pose[3];dy=(w[1]-pose[1])/pose[3];c=math.cos(pose[2]);s=math.sin(pose[2]);assert near(dx*c+dy*s,x) and near(-dx*s+dy*c,y)
print('[PASS] 5000 independent legacy uniform pose composition / inverse cases (Python oracle only)')
