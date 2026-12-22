"""Independent reference for quad-ring geometry; does not execute Dart."""
import math,random
from collections import defaultdict,Counter,deque
rng=random.Random(67)
def key(a,b):return tuple(sorted((a,b)))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def lerp(a,b,t):return tuple(x+(y-x)*t for x,y in zip(a,b))
def tris(q):return [(q[0],q[1],q[2]),(q[0],q[2],q[3])]
def incidence(faces):
    e=defaultdict(list)
    for f in faces:
        for a,b in zip(f,f[1:]+f[:1]):e[key(a,b)].append((a,b))
    return e
def volume(v,f):return sum(dot(v[a],cross(v[b],v[c]))/6 for a,b,c in f)
def area(v,f):return sum(math.sqrt(dot(n,n))/2 for a,b,c in f for n in [cross(sub(v[b],v[a]),sub(v[c],v[a]))])
# Analytic box quads, outward winding; graph walk from any boundary edge.
q=[(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]
def cut(v,quads,root,count,slide):
    adjacency=defaultdict(list)
    for i,p in enumerate(quads):
        for j in range(4):adjacency[key(p[j],p[(j+1)%4])].append((i,j))
    start={root:root[0]};todo=deque([root]);done=set();selected={}
    while todo:
        e=todo.popleft()
        if e in done:continue
        done.add(e)
        for i,j in adjacency[e]:
            if i in selected:
                assert (selected[i]-j)%2==0
                continue
            selected[i]=j;p=quads[i];op=key(p[(j+2)%4],p[(j+3)%4]);a=p[(j+3)%4] if start[e]==p[j] else p[(j+2)%4]
            assert op not in start or start[op]==a
            start[op]=a;todo.append(op)
    out=list(v);mid={}
    for e,a in start.items():
        b=e[1] if a==e[0] else e[0];ids=[]
        for k in range(1,count+1):
            t=k/(count+1);t=t+(1-t)*slide if slide>=0 else t*(1+slide);ids.append(len(out));out.append(lerp(v[a],v[b],t))
        mid[e]=ids
    def line(a,b):
        e=key(a,b);return [a]+(mid[e] if start[e]==a else mid[e][::-1])+[b]
    f=[];origin=[]
    for i,p in enumerate(quads):
        if i not in selected:f+=tris(p);origin += [i,i];continue
        j=selected[i];a=line(p[j],p[(j+1)%4]);b=line(p[(j+3)%4],p[(j+2)%4])
        for k in range(count+1):f+=tris((a[k],a[k+1],b[k+1],b[k]));origin += [i,i]
    return out,f,origin,done
for k in range(240):
    lx,ly,lz=[rng.uniform(.2,2) for _ in range(3)];ox,oy,oz=[rng.uniform(-1,1) for _ in range(3)]
    v=[(ox+x*lx,oy+y*ly,oz+z*lz) for x,y,z in [(0,0,0),(1,0,0),(1,0,1),(0,0,1),(0,1,0),(1,1,0),(1,1,1),(0,1,1)]]
    base=[f for p in q for f in tris(p)];root=rng.choice(list({key(a,b) for p in q for a,b in zip(p,p[1:]+p[:1])}));c=k%8+1;slide=rng.uniform(-.75,.75)
    w,f,origin,ring=cut(v,q,root,c,slide);e=incidence(f)
    assert len(ring)==4 and len(w)==8+4*c and len(f)==12+8*c
    assert all(len(x)==2 and x[0]==x[1][::-1] for x in e.values())
    assert len(w)-len(e)+len(f)==2
    assert math.isclose(volume(w,f),lx*ly*lz,rel_tol=1e-9) and math.isclose(area(w,f),area(v,base),rel_tol=1e-9)
    axis=next(i for i in range(3) if v[root[0]][i]!=v[root[1]][i]);assert all(sum(v[a][i]!=v[b][i] for i in range(3))==1 and v[a][axis]!=v[b][axis] for a,b in ring)
    for t,i in zip(f,origin):
        p=q[i];n=cross(sub(v[p[1]],v[p[0]]),sub(v[p[2]],v[p[0]]));assert dot(n,cross(sub(w[t[1]],w[t[0]]),sub(w[t[2]],w[t[0]])))>0
        assert all(abs(dot(n,sub(w[j],v[p[0]])))<1e-9 for j in t)
print('[PASS] 240 independent box ring cuts, 1–8 cuts, varied slide, winding, volume, area and Euler')
for k in range(100):
    # A convex fan without an interior vertex, then extrude its full boundary.
    n=5+k%12;r=rng.uniform(.2,1.5);h=rng.uniform(.05,1.5)
    v=[(r*math.cos(i*math.tau/n),r*math.sin(i*math.tau/n),0) for i in range(n)];f=[(0,i,i+1) for i in range(1,n-1)];e=incidence(f)
    assert sum(len(x)==1 for x in e.values())==n and sum(len(x)==2 for x in e.values())==n-3
    w=v+[(x,y,h) for x,y,z in v];out=[tuple(i+n for i in t) for t in f]
    for a in range(n):b=(a+1)%n;out+=tris((a,b,b+n,a+n))
    assert len(out)==3*n-2 and len(w)==2*n
    e=incidence(out);assert sum(len(x)==1 for x in e.values())==n and all(len(x)==1 or len(x)==2 and x[0]==x[1][::-1] for x in e.values())
    closed=out+[tuple(reversed(t)) for t in f];assert math.isclose(volume(w,closed),area(v,f)*h,rel_tol=1e-9)
print('[PASS] 100 convex polygon boundaries and full-region extrusion references')
for _ in range(2000):
    a=(rng.random(),rng.random());b=(rng.random(),rng.random());t=rng.random();u=lerp(a,b,t)
    assert all(min(x,y)-1e-15<=z<=max(x,y)+1e-15 for x,y,z in zip(a,b,u))
    assert all(abs(x-y)<1e-12 for x,y in zip(u,lerp(b,a,1-t)))
print('[PASS] 2,000 affine edge UV interpolation references')
