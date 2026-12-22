"""Independent numerical references, not execution of Dart/Rust."""
import bisect,math,random
from itertools import accumulate
from collections import Counter
R=random.Random(76)
def lerp(a,b,t):return tuple(x+(y-x)*t for x,y in zip(a,b))
def trim(p,attrs,start,end):
    d=[0,*accumulate(math.dist(a,b) for a,b in zip(p,p[1:]))];lo,hi=d[-1]*start,d[-1]*end;eps=d[-1]*1e-9
    def at(s):
        i=min(len(d)-2,max(0,bisect.bisect_right(d,s)-1));t=(s-d[i])/(d[i+1]-d[i]);return lerp(p[i],p[i+1],t),lerp(attrs[i],attrs[i+1],t)
    return [at(lo),*((p[i],attrs[i]) for i in range(1,len(d)-1) if lo+eps<d[i]<hi-eps),at(hi)]
for _ in range(500):
    xs=[0,*sorted(R.uniform(.01,3.99) for _ in range(14)),4];p=[(x,0,0) for x in xs];a=[(1+x/4,-90+45*x) for x in xs];lo=R.uniform(0,.45);hi=R.uniform(.55,1)
    q=trim(p,a,lo,hi);z=trim(p[::-1],a[::-1],1-hi,1-lo)[::-1]
    assert len(q)==len(z) and all(math.dist(u[0],v[0])<1e-10 and math.dist(u[1],v[1])<1e-10 for u,v in zip(q,z))
    assert abs(q[0][0][0]-4*lo)<1e-10 and abs(q[-1][0][0]-4*hi)<1e-10
    assert all(abs(r[0]-(1+x[0]/4))<1e-10 and abs(r[1]-(-90+45*x[0]))<1e-10 for x,r in q)
print('[PASS] 500 arc length trim/reverse/linear attribute cases')
for _ in range(200):
    p=[(i/10,math.sin(i/8)*.3,math.cos(i/6)*.2) for i in range(33)];a=[(1+i/32,2*i) for i in range(33)];lo=R.uniform(0,.49);hi=R.uniform(.51,1)
    q=trim(p,a,lo,hi);length=sum(math.dist(x[0],y[0]) for x,y in zip(q,q[1:]));full=sum(math.dist(x,y) for x,y in zip(p,p[1:]));assert abs(length-full*(hi-lo))<1e-10
    rev=trim(p[::-1],a[::-1],1-hi,1-lo)[::-1];assert len(rev)==len(q) and all(math.dist(x[0],y[0])<1e-10 for x,y in zip(q,rev))
print('[PASS] 200 curved sampled path trim length and retained corner cases')
def cross2(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def convex(p):return all(cross2(p[i],p[(i+1)%len(p)],p[j])>1e-8 for i in range(len(p)) for j in range(len(p)) if j not in (i,(i+1)%len(p)))
def vol(v,f):
    return sum((a[0]*(b[1]*c[2]-b[2]*c[1])+a[1]*(b[2]*c[0]-b[0]*c[2])+a[2]*(b[0]*c[1]-b[1]*c[0]))/6 for a,b,c in ([v[i] for i in tri] for tri in f))
for _ in range(300):
    n=R.randint(3,24);rx,ry=R.uniform(.3,1.4),R.uniform(.3,1.4);phase=R.uniform(0,2*math.pi);aspect=R.uniform(.25,2);L=R.uniform(.2,3);radius=R.uniform(.03,.3);q=[(rx*math.cos(phase+2*math.pi*j/n),ry*math.sin(phase+2*math.pi*j/n)) for j in range(n)]
    assert convex(q) and not convex(q[::-1]);bad=q[:];bad[1]=bad[0];assert not convex(bad)
    area=sum(cross2((0,0),q[j],q[(j+1)%n]) for j in range(n))/2;assert abs(area-n*rx*ry*math.sin(2*math.pi/n)/2)<1e-10
    v=[(x,radius*y,radius*aspect*z) for x in (0,L) for y,z in q];f=[]
    for j in range(n):a=j;b=(j+1)%n;c=b+n;d=a+n;f.extend([(a,b,c),(a,c,d)])
    for j in range(1,n-1):f.extend([(0,j+1,j),(n,n+j,n+j+1)])
    e=Counter((a,b) for t in f for a,b in zip(t,t[1:]+t[:1]));assert all(c==1 and e[b,a]==1 for (a,b),c in e.items());assert len(v)-len(e)//2+len(f)==2
    assert abs(vol(v,f)-area*L*radius**2*aspect)<1e-10
    lengths=[math.hypot(q[(j+1)%n][0]-q[j][0],aspect*(q[(j+1)%n][1]-q[j][1])) for j in range(n)];u=[0,*[x/sum(lengths) for x in accumulate(lengths)]];assert abs(u[-1]-1)<1e-12 and all(a<b for a,b in zip(u,u[1:]))
assert not convex([(0,0),(1,1),(0,1),(1,0)]) and not convex([(0,0),(2,0),(1,.2),(2,2),(0,2)])
print('[PASS] 300 convex profile extrusion volume, winding, Euler, UV perimeter and invalid profiles')
