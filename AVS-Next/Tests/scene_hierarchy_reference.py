"""Independent matrix / parent propagation reference (not Rust execution)."""
import math, random

def add(a,b): return tuple(x+y for x,y in zip(a,b))
def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def mul(a,k): return tuple(x*k for x in a)
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def mv(m,v): return tuple(sum(m[j][i]*v[j] for j in range(3)) for i in range(3))
def mm(a,b): return tuple(mv(a,c) for c in b)
def transpose(m): return tuple(zip(*m))
def length(a): return math.sqrt(dot(a,a))
B=((1.,0.,0.),(0.,1.,0.),(0.,0.,1.))
def rotation(axis,a):
    s,c=math.sin(math.radians(a)),math.cos(math.radians(a))
    return tuple(add(add(mul(v,c),mul(cross(axis,v),s)),mul(axis,dot(axis,v)*(1-c))) for v in B)
def orientation(a): return mm(rotation(B[2],a[2]),mm(rotation(B[1],a[1]),rotation(B[0],a[0])))
def linear(a,s): return tuple(mul(v,k) for v,k in zip(orientation(a),s))
def inverse(a,s): return tuple(tuple(v[i]/s[i] for i in range(3)) for v in transpose(orientation(a)))
def decompose(m):
    scales=tuple(map(length,m));r=tuple(mul(v,1/k) for v,k in zip(m,scales))
    if any(abs(dot(r[i],r[j]))>=1e-8 for i,j in ((0,1),(0,2),(1,2))) or dot(cross(r[0],r[1]),r[2])<=1-1e-8: raise ValueError('shear')
    cy=math.hypot(r[0][0],r[0][1]);y=math.atan2(-r[0][2],cy)
    x,z=(math.atan2(r[1][2],r[2][2]),math.atan2(r[0][1],r[0][0])) if cy>1e-10 else (0.,math.atan2(-r[1][0],r[1][1]))
    return tuple(map(math.degrees,(x,y,z))),scales

def near(a,b,t=1e-7): assert length(sub(a,b))<t,(a,b)

def legacy_apply(a,s,v):
    # direct point transform independent of matrix packing
    x,y,z=(v[i]*s[i] for i in range(3));u,v,w=map(math.radians,a)
    y,z=math.cos(u)*y-math.sin(u)*z,math.sin(u)*y+math.cos(u)*z
    x,z=math.cos(v)*x+math.sin(v)*z,-math.sin(v)*x+math.cos(v)*z
    return (math.cos(w)*x-math.sin(w)*y,math.sin(w)*x+math.cos(w)*y,z)

if __name__=='__main__':
    rng=random.Random(186)
    for i in range(5000):
        a=[rng.uniform(-180,180) for _ in range(3)]
        if i%20==0:a[1]=rng.choice([-90,90,-89.999999,89.999999])
        s=[rng.uniform(.1,4) for _ in range(3)];v=[rng.uniform(-5,5) for _ in range(3)]
        m=linear(a,s);near(mv(m,v),legacy_apply(a,s,v));near(mv(inverse(a,s),mv(m,v)),v)
        b,k=decompose(m)
        for x,y in zip(m,linear(b,k)):near(x,y)
        # parent rigid world delta propagates child's world transform, not its source mesh.
        d=rotation(B[i%3],rng.uniform(-180,180));p=[rng.uniform(-10,10) for _ in range(3)];q=[rng.uniform(-10,10) for _ in range(3)]
        new=mm(d,m);delta=mm(new,inverse(a,s))
        near(add(q,mv(delta,v)),add(q,mv(d,v)))
        child=add(p,mv(m,v));near(add(q,mv(delta,sub(child,p))),add(q,mv(new,v)))
        b,k=decompose(mm(delta,m))
        for x,y in zip(mm(delta,m),linear(b,k)):near(x,y)
    try:decompose(((1,0,0),(1,1,0),(0,0,1)))
    except ValueError:pass
    else:raise AssertionError('shear accepted')
    print('[PASS] 5000 independent TRS / parent world delta cases, gimbal positions and shear rejection (not Rust execution)')
