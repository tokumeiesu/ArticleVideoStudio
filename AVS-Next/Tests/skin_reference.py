"""Independent numerical check, not execution of Dart or Rust implementation."""
import math,random,json
import numpy as np
R=random.Random(9801)
def rot(v,a):
    x,y,z=np.radians(a);u=v[0]*math.cos(z)-v[1]*math.sin(z);w=v[0]*math.sin(z)+v[1]*math.cos(z);q=w*math.cos(x)-v[2]*math.sin(x);r=w*math.sin(x)+v[2]*math.cos(x)
    return np.array([u*math.cos(y)+r*math.sin(y),q,-u*math.sin(y)+r*math.cos(y)])
def homogeneous(a,p):
    x,y,z=np.radians(a);cx,sx=math.cos(x),math.sin(x);cy,sy=math.cos(y),math.sin(y);cz,sz=math.cos(z),math.sin(z)
    m=np.eye(4);m[:3,:3]=np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
    m[:3,3]=p;return m
count=0
for _ in range(300):
    n=R.randint(1,16);parent=[None]+[R.randrange(i) for i in range(1,n)];local=[np.array([R.uniform(-.3,.3) for _ in range(3)]) for i in range(n)];angles=[[R.uniform(-180,180) for _ in range(3)] for i in range(n)];frames=[];world=[];mat=[]
    for i in range(n):
        p=parent[i];b=np.column_stack([rot(v,angles[i]) for v in np.eye(3)])
        if p is None:frames.append((local[i],b));world.append(local[i]);mat.append(homogeneous(angles[i],local[i]))
        else:
            t,a=frames[p];frames.append((t+a@local[i],a@b));world.append(world[p]+local[i]);mat.append(mat[p]@homogeneous(angles[i],local[i]))
        assert np.max(abs(frames[i][0]-mat[i][:3,3]))<1e-12
        assert np.max(abs(frames[i][1]-mat[i][:3,:3]))<1e-12
    for _ in range(8):
        p=np.array([R.uniform(-1,1) for _ in range(3)]);near=sorted((float(np.dot(p-q,p-q)),i) for i,q in enumerate(world))[:4];w=[(i,1/d) for d,i in near];total=sum(t for i,t in w);row=json.loads(json.dumps([(i,t/total) for i,t in w]));assert abs(sum(t for i,t in row)-1)<1e-12
        got=sum(t*(frames[i][0]+frames[i][1]@(p-world[i])) for i,t in row);expected=sum(t*(mat[i]@np.r_[p-world[i],1])[:3] for i,t in row);assert np.max(abs(got-expected))<1e-12;count+=1
        # Identity bind inverse returns rest point regardless of joint position.
        assert np.max(abs(sum(t*(world[i]+p-world[i]) for i,t in row)-p))<1e-12
        if len(row)>1:
            target=row[0][0];a=R.random();others=row[1:];s=sum(t for i,t in others);new=[(target,a)]+[(i,t*(1-a)/s) for i,t in others];assert abs(sum(t for i,t in new)-1)<1e-12
print(f'[PASS] 300 pose hierarchies, {count} weighted vertices and identity binds; normalized edits')
