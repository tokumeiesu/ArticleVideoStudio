"""Independent path deformation checks. Does not execute Dart/Rust."""
import math, random

def add(a,b): return tuple(x+y for x,y in zip(a,b))
def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def mul(a,k): return tuple(x*k for x in a)
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(a): return math.sqrt(dot(a,a))
def unit(a):
    n=norm(a)
    if n<1e-8: raise ValueError('degenerate')
    return mul(a,1/n)
def mix(a,b,t): return add(mul(a,1-t),mul(b,t))
def close(a,b,eps=1e-9): assert norm(sub(a,b))<eps,(a,b)
def transport(n,a,b):
    v=cross(a,b);c=dot(a,b)
    return unit(sub(add(add(n,cross(v,n)),mul(cross(v,cross(v,n)),1/(1+c))),mul(b,dot(add(add(n,cross(v,n)),mul(cross(v,cross(v,n)),1/(1+c))),b))))
def rotate_reference(n,a,b):
    v=cross(a,b);s=norm(v);c=dot(a,b)
    if s<1e-12:return n
    k=mul(v,1/s);theta=math.atan2(s,c)
    return add(add(mul(n,math.cos(theta)),mul(cross(k,n),math.sin(theta))),mul(k,dot(k,n)*(1-math.cos(theta))))
def frames(path,axis):
    length=[0.];seg=[]
    for a,b in zip(path,path[1:]):
        d=sub(b,a);seg.append(unit(d));length.append(length[-1]+norm(d))
    ts=[seg[0]]+[unit(add(a,b)) for a,b in zip(seg,seg[1:])]+[seg[-1]]
    seed=[0.]*3;seed[(axis+1)%3]=1.
    if abs(dot(seed,ts[0]))>=.9:seed[(axis+1)%3]=0.;seed[(axis+2)%3]=1.
    ns=[unit(sub(seed,mul(ts[0],dot(seed,ts[0]))))]
    for a,b in zip(ts,ts[1:]):ns.append(transport(ns[-1],a,b))
    return length,ts,ns

def deform(path,p,axis,lo,hi,scale):
    lengths,ts,ns=frames(path,axis);s=(p[axis]-lo)/(hi-lo)*lengths[-1];j=next((i for i in range(1,len(path)) if lengths[i]>=s),len(path)-1);a=(s-lengths[j-1])/(lengths[j]-lengths[j-1]);t=unit(mix(ts[j-1],ts[j],a));n0=mix(ns[j-1],ns[j],a);n=unit(sub(n0,mul(t,dot(t,n0))));b=cross(t,n)
    return add(mix(path[j-1],path[j],a),add(mul(n,p[(axis+1)%3]*scale),mul(b,p[(axis+2)%3]*scale))), (t,n,b)

rng=random.Random(83)
for _ in range(300):
    axis=rng.randrange(3);lo=-rng.uniform(.5,2);hi=rng.uniform(.5,2);a=rng.uniform(-2,-.5);b=rng.uniform(.5,2);scale=rng.uniform(.05,1.5)
    path=[tuple(s if j==axis else 0. for j in range(3)) for s in (a,b)]
    for _ in range(5):
        p=[rng.uniform(-1,1) for j in range(3)];p[axis]=rng.uniform(lo,hi)
        q,_axes=deform(path,p,axis,lo,hi,scale)
        expected=[x*scale for x in p];expected[axis]=a+(b-a)*(p[axis]-lo)/(hi-lo)
        close(q,expected)
print('PASS 300 affine path layouts (1500 vertices), all axes')
for _ in range(300):
    # Gentle spatial paths with analytic centerline samples and varying spacing.
    count=rng.randrange(4,24);ts=sorted([0.,1.]+[rng.uniform(.01,.99) for _ in range(count-2)])
    h=rng.uniform(.05,.5);k=rng.uniform(.05,.5)
    path=[(4*t-2,h*math.sin(2*math.pi*t),k*math.sin(math.pi*t)) for t in ts]
    lengths,tangents,normals=frames(path,0)
    for i in range(len(path)):
        t,n=tangents[i],normals[i];b=cross(t,n);assert abs(dot(t,n))<1e-10;assert abs(norm(b)-1)<1e-10
        if i:close(n,rotate_reference(normals[i-1],tangents[i-1],t))
        u=lengths[i]/lengths[-1];q,ax=deform(path,(u,.13,-.07),0,0,1,.5)
        close(q,add(path[i],add(mul(n,.065),mul(b,-.035))))
    # Array centers fitted by axial distance; no vertex count change.
    for x in (0.,.25,.5,.75,1.):
        q,ax=deform(path,(x,0.,0.),0,0,1,.5)
        target=x*lengths[-1];j=next((i for i in range(1,len(path)) if lengths[i]>=target),len(path)-1)
        assert abs(norm(sub(q,path[j-1]))-(target-lengths[j-1]))<1e-9
print('PASS 300 spatial paths: independent Rodrigues rotation, frame orthogonality, arclength and array centers')
for path in [[(0.,0.,0.)]*2,[(0.,0.,0.),(1.,0.,0.),(0.,0.,0.)]]:
    try:frames(path,0)
    except ValueError:pass
    else:raise AssertionError('invalid path accepted')
print('PASS zero-length and reversal rejection')
