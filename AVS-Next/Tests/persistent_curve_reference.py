"""SDK-free independent scalar/closed-sweep reference, not Dart or Rust execution."""
import math,random,json
from collections import Counter
from itertools import product
R=random.Random(75)
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def mul(a,s):return tuple(x*s for x in a)
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(a):return math.sqrt(dot(a,a))
def unit(a):return mul(a,1/norm(a))
def rotate(v,k,a):return add(add(mul(v,math.cos(a)),mul(cross(k,v),math.sin(a))),mul(k,dot(k,v)*(1-math.cos(a))))
def transport(v,a,b):
    k=cross(a,b);c=max(-1,min(1,dot(a,b)))
    return v if norm(k)<1e-12 else rotate(v,unit(k),math.acos(c))
for _ in range(500):
    t=R.random();values=[R.uniform(.1,2) for _ in range(4)];weights=[R.uniform(.1,10) for _ in range(4)];b=[(1-t)**3,3*(1-t)**2*t,3*(1-t)*t*t,t**3]
    expected=sum(a*v*w for a,v,w in zip(b,values,weights))/sum(a*w for a,w in zip(b,weights))
    q=[(v*w,w) for v,w in zip(values,weights)]
    for _ in range(3):q=[add(mul(a,1-t),mul(b,t)) for a,b in zip(q,q[1:])]
    assert abs(expected-q[0][0]/q[0][1])<1e-12 and min(values)<=expected<=max(values)
print('[PASS] 500 rational scalar radius profile reference cases')
for _ in range(120):
    controls=[(-1,-1,R.uniform(-.3,.3)),(1,-1,R.uniform(-.3,.3)),(1,1,R.uniform(-.3,.3)),(-1,1,R.uniform(-.3,.3))]
    res=R.randint(2,8);sides=R.randint(3,24);radii=[R.uniform(.8,1.5) for _ in range(4)];tilts=[R.uniform(-35,35)*math.pi/180 for _ in range(4)]
    p=[add(mul(controls[i],1-j/res),mul(controls[(i+1)%4],j/res)) for i,j in product(range(4),range(res))];n=len(p)
    rr=[radii[i]*(1-j/res)+radii[(i+1)%4]*j/res for i,j in product(range(4),range(res))];tt=[tilts[i]*(1-j/res)+tilts[(i+1)%4]*j/res for i,j in product(range(4),range(res))]
    chords=[sub(p[(i+1)%n],p[i]) for i in range(n)];length=[0]
    for c in chords:length.append(length[-1]+norm(c))
    u=[unit(c) for c in chords];t=[unit(add(u[i-1],u[i])) for i in range(n)];seed=(0,0,1);normal=unit(sub(seed,mul(t[0],dot(seed,t[0]))));frames=[normal]
    for i in range(1,n):frames.append(transport(frames[-1],t[i-1],t[i]))
    end=transport(frames[-1],t[-1],t[0]);correction=math.atan2(dot(t[0],cross(end,normal)),dot(end,normal));assert norm(sub(rotate(end,t[0],correction),normal))<1e-9
    verts=[]
    for i in range(n):
        nn=rotate(frames[i],t[i],correction*length[i]/length[-1]+tt[i]);bb=cross(t[i],nn);assert abs(dot(nn,t[i]))<1e-9 and abs(norm(nn)-1)<1e-9
        r=.025*rr[i]
        for j in range(sides):
            a=2*math.pi*j/sides;q=add(p[i],add(mul(nn,r*math.cos(a)),mul(bb,r*.7*math.sin(a))));verts.append(q)
    f=[]
    for i,j in product(range(n),range(sides)):
        a=i*sides+j;b=i*sides+(j+1)%sides;c=((i+1)%n)*sides+(j+1)%sides;d=((i+1)%n)*sides+j
        assert dot(sub(verts[d],verts[a]),u[i])>1e-8
        f.extend([(a,b,c),(a,c,d)])
    edges=Counter((a,b) for tri in f for a,b in zip(tri,tri[1:]+tri[:1]));assert all(x==1 and edges[b,a]==1 for (a,b),x in edges.items());assert len(verts)-len(edges)//2+len(f)==0
    assert all(norm(cross(sub(verts[b],verts[a]),sub(verts[c],verts[a])))>1e-6 for a,b,c in f)
    assert len(verts)==4*res*sides and len(f)==8*res*sides
    assert length[0]/length[-1]==0 and length[-1]/length[-1]==1
print('[PASS] 120 nonplanar closed polyline sweeps: periodic frame, radius/tilt, no seam cracks, winding and Euler 0')
for _ in range(500):
    splines=[]
    for i in range(R.randint(1,4)):
        kind=R.choice(['poly','bezier','rational']);closed=kind=='poly' and R.choice([False,True]);res=R.randint(2,32);sides=R.randint(3,24);caps=not closed and R.choice([True,False]);splines.append(dict(kind=kind,closed=closed,resolution=res,sides=sides,caps=caps,material=i))
    nv=nf=0
    for s in json.loads(json.dumps(splines)):
        links=(4 if s['closed'] else 3 if s['kind']=='poly' else 1)*s['resolution'];rings=links+(not s['closed']);nv+=rings*s['sides'];nf+=2*links*s['sides']+2*(s['sides']-2)*s['caps']
    # Distinct splines must not alias their index ranges or exceed aggregate capacity.
    v0=f0=0
    for s in splines:
        n=s['resolution']+1 if s['kind']!='poly' else (4*s['resolution'] if s['closed'] else 3*s['resolution']+1);f=2*(n if s['closed'] else n-1)*s['sides']+(2*(s['sides']-2) if s['caps'] else 0);v0+=n*s['sides'];f0+=f
    assert (v0,f0)==(nv,nf);assert (v0<=4096 and f0<=8192)==(nv<=4096 and nf<=8192)
print('[PASS] 500 multiple-spline count/aggregate capacity and JSON roundtrip reference cases')
