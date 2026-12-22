"""Independent SDK-free mathematical checks, not execution of Dart or Rust."""
import math,random
from collections import Counter
from itertools import product
R=random.Random(740)

def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def mul(a,t):return tuple(x*t for x in a)
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def unit(a):return mul(a,1/math.sqrt(dot(a,a)))
def norm(a):return math.sqrt(dot(a,a))
def near(a,b,tol=1e-9):return norm(sub(a,b))<tol

def de_casteljau(p,w,t):
    q=[tuple(x*s for x in a)+(s,) for a,s in zip(p,w)]
    for _ in range(3):q=[add(mul(a,1-t),mul(b,t)) for a,b in zip(q,q[1:])]
    return tuple(x/q[0][3] for x in q[0][:3])
for _ in range(500):
    p=[tuple(R.uniform(-2,2) for _ in range(3)) for _ in range(4)];w=[R.uniform(.1,10) for _ in p];t=R.random();b=[(1-t)**3,3*(1-t)**2*t,3*(1-t)*t*t,t**3]
    v=tuple(sum(b[i]*w[i]*p[i][a] for i in range(4))/sum(x*y for x,y in zip(b,w)) for a in range(3))
    assert near(v,de_casteljau(p,w,t));assert near(de_casteljau(p,w,0),p[0]);assert near(de_casteljau(p,w,1),p[-1]);assert near(v,de_casteljau(p[::-1],w[::-1],1-t))
print('[PASS] 500 rational cubic/de Casteljau and reverse/endpoints cases')

# Independent shortest-arc rotation (axis-angle rather than rational Rodrigues form).
for _ in range(500):
    a=unit(tuple(R.uniform(-1,1) for _ in range(3)));b=unit(tuple(R.uniform(-1,1) for _ in range(3)));c=dot(a,b)
    if c<-.99999:continue
    seed=(0,1,0) if abs(a[1])<.9 else (1,0,0);n=unit(sub(seed,mul(a,dot(seed,a))))
    v=cross(a,b);r=add(add(n,cross(v,n)),mul(cross(v,cross(v,n)),1/(1+c)));r=unit(sub(r,mul(b,dot(r,b))))
    k=unit(v);theta=math.acos(max(-1,min(1,c)));expected=add(add(mul(n,math.cos(theta)),mul(cross(k,n),math.sin(theta))),mul(k,dot(k,n)*(1-math.cos(theta))))
    assert near(r,expected) and abs(dot(r,b))<1e-9 and abs(norm(r)-1)<1e-9
print('[PASS] 500 rotation-minimizing frame reference cases')

# Straight tapered elliptical polygon tube, analytic frustum volume and winding.
for _ in range(240):
    n=R.randint(3,33);s=R.randint(3,24);r=R.uniform(.04,.4);t=R.uniform(.1,2);aspect=R.uniform(.25,2);length=R.uniform(.5,3);caps=R.choice([True,False])
    p=[(length*i/(n-1),r*(1+(t-1)*i/(n-1))*math.cos(2*math.pi*j/s),r*(1+(t-1)*i/(n-1))*aspect*math.sin(2*math.pi*j/s)) for i in range(n) for j in range(s)]
    f=[]
    for i,j in product(range(n-1),range(s)):
        a=i*s+j;b=i*s+(j+1)%s;c=(i+1)*s+(j+1)%s;d=(i+1)*s+j;f.extend([(a,b,c),(a,c,d)])
    if caps:
        for j in range(1,s-1):f.extend([(0,j+1,j),((n-1)*s,(n-1)*s+j,(n-1)*s+j+1)])
    assert len(f)==2*(n-1)*s+(2*(s-2) if caps else 0)
    e=Counter((a,b) for tri in f for a,b in zip(tri,tri[1:]+tri[:1]));keys={tuple(sorted(k)) for k in e};boundary=0
    for a,b in keys:
        x,y=e[a,b],e[b,a];assert x+y in (1,2);assert x<=1 and y<=1;boundary+=x+y==1
    assert boundary==(0 if caps else 2*s);assert len(p)-len(keys)+len(f)==(2 if caps else 0)
    assert all(norm(cross(sub(p[b],p[a]),sub(p[c],p[a])))>1e-6 for a,b,c in f)
    if caps:
        actual=sum(dot(p[a],cross(p[b],p[c]))/6 for a,b,c in f);expected=s*math.sin(2*math.pi/s)/2*r*r*aspect*length*(1+t+t*t)/3;assert math.isclose(actual,expected,rel_tol=1e-10)
print('[PASS] 240 straight tapered tube topology, winding, cap and analytic volume cases')

def bend(p,k,a):
    r=(a+1)%3;t=k*p[a];q=list(p);q[a]=(1+k*p[r])*math.sin(t)/k;q[r]=p[r]*math.cos(t)-2*math.sin(t/2)**2/k;return tuple(q)
for _ in range(500):
    p=tuple(R.uniform(-1,1) for _ in range(3));k=R.choice([-1,1])*R.uniform(.01,.5);a=R.randrange(3);r=(a+1)%3;z=bend(p,k,a)
    assert math.isclose(z[a]**2+(z[r]+1/k)**2,(p[r]+1/k)**2,rel_tol=1e-10)
    h=1e-6;J=[]
    for i in range(3):
        u=list(p);v=list(p);u[i]+=h;v[i]-=h;J.append(mul(sub(bend(u,k,a),bend(v,k,a)),1/(2*h)))
    assert math.isclose(dot(J[0],cross(J[1],J[2])),1+k*p[r],rel_tol=1e-7)
print('[PASS] 500 circular bend radius and positive Jacobian reference cases')

# Curved 3D monotonic paths, independently transported using axis-angle.
for _ in range(120):
    p=[(-1.5,0,0),(-.6,R.uniform(-.5,.5),R.uniform(-.5,.5)),(.6,R.uniform(-.5,.5),R.uniform(-.5,.5)),(1.5,0,0)];w=[R.uniform(.7,1.4) for _ in p];n=17;s=12;r=.05
    path=[de_casteljau(p,w,i/(n-1)) for i in range(n)];chords=[unit(sub(b,a)) for a,b in zip(path,path[1:])];t=[chords[0],*[unit(add(a,b)) for a,b in zip(chords,chords[1:])],chords[-1]]
    seed=(0,1,0);normal=unit(sub(seed,mul(t[0],dot(seed,t[0]))));verts=[]
    for i,axis in enumerate(t):
        if i:
            c=max(-1,min(1,dot(t[i-1],axis)));v=cross(t[i-1],axis)
            if norm(v)>1e-10:
                k=unit(v);angle=math.acos(c);normal=add(add(mul(normal,math.cos(angle)),mul(cross(k,normal),math.sin(angle))),mul(k,dot(k,normal)*(1-math.cos(angle))))
            normal=unit(sub(normal,mul(axis,dot(axis,normal))))
        b=cross(axis,normal);assert abs(dot(normal,axis))<1e-9
        for j in range(s):
            angle=j*2*math.pi/s;q=add(path[i],add(mul(normal,r*math.cos(angle)),mul(b,r*math.sin(angle))))
            assert abs(norm(sub(q,path[i]))-r)<1e-9
            if i:assert dot(sub(q,verts[(i-1)*s+j]),chords[i-1])>1e-8
            verts.append(q)
    for i,j in product(range(n-1),range(s)):
        a=i*s+j;b=i*s+(j+1)%s;c=(i+1)*s+(j+1)%s;d=(i+1)*s+j
        for x,y,z in [(a,b,c),(a,c,d)]:
            normal=cross(sub(verts[y],verts[x]),sub(verts[z],verts[x]));radial=sub(verts[x],path[x//s]);assert dot(normal,radial)>0
print('[PASS] 120 curved 3D paths, transported frame, outward side winding and local fold checks')
