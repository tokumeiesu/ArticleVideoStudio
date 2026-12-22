"""Independent CPU reference for seam-cut disk charts and harmonic UVs.
Does not execute Dart or Rust. Uses direct linear solves as an oracle.
"""
import math, random
from collections import defaultdict

def key(a,b): return tuple(sorted((a,b)))
def topology(v,f,seams):
    inc=defaultdict(list); parent=list(range(3*len(f)))
    for i,t in enumerate(f):
        for j in range(3): inc[key(t[j],t[(j+1)%3])].append((3*i+j,3*i+(j+1)%3))
    def root(i):
        while parent[i]!=i: i=parent[i]
        return i
    def vertex(i): return f[i//3][i%3]
    def join(a,b): parent[root(a)]=root(b)
    graph=defaultdict(set)
    for k,es in inc.items():
        assert len(es)<=2
        if len(es)!=2: continue
        (a,b),(c,d)=es
        assert vertex(a)==vertex(d) and vertex(b)==vertex(c)
        if k in seams: continue
        join(a,d);join(b,c);graph[a//3].add(c//3);graph[c//3].add(a//3)
    remaining=set(range(len(f))); charts=[]
    while remaining:
        q=[min(remaining)];remaining.remove(q[0]); faces=[]
        while q:
            i=q.pop();faces.append(i)
            for j in sorted(graph[i]&remaining): remaining.remove(j);q.append(j)
        corners=[3*i+j for i in sorted(faces) for j in range(3)]
        nodes=sorted({root(c) for c in corners}); edges=defaultdict(list);adj=defaultdict(set)
        for c in corners:
            a,b=root(c),root(c//3*3+(c+1)%3);assert a!=b
            edges[key(a,b)].append((a,b));adj[a].add(b);adj[b].add(a)
        assert len(nodes)-len(edges)+len(faces)==1
        boundary={}; incoming=set()
        for es in edges.values():
            assert len(es)<=2
            if len(es)==2: assert es[0]==es[1][::-1];continue
            a,b=es[0];assert a not in boundary and b not in incoming;boundary[a]=b;incoming.add(b)
        assert len(boundary)>=3 and set(boundary)==incoming
        start=min(boundary);loop=[start];at=boundary[start]
        while at!=start: assert at not in loop;loop.append(at);at=boundary[at]
        assert len(loop)==len(boundary)
        lengths=[math.dist(v[vertex(a)],v[vertex(loop[(i+1)%len(loop)])]) for i,a in enumerate(loop)]
        coords={i:(0.,0.) for i in nodes};length=sum(lengths);distance=0
        for i,a in enumerate(loop):
            t=2*math.pi*distance/length;coords[a]=(math.cos(t),math.sin(t));distance+=lengths[i]
        inner=[i for i in nodes if i not in boundary];charts.append((corners,root,adj,inner,coords))
    return charts

def direct(adj,inner,coords):
    # Solve Dirichlet Laplacian by Gaussian elimination (two RHS).
    n=len(inner);indices={a:i for i,a in enumerate(inner)};m=[]
    for a in inner:
        row=[0.]*(n+2);row[indices[a]]=len(adj[a])
        for b in adj[a]:
            if b in indices: row[indices[b]]-=1
            else: row[n]+=coords[b][0];row[n+1]+=coords[b][1]
        m.append(row)
    for i in range(n):
        d=m[i][i];assert d>0;m[i]=[x/d for x in m[i]]
        for j in range(n):
            if j!=i:
                d=m[j][i];m[j]=[x-d*y for x,y in zip(m[j],m[i])]
    return {a:tuple(m[i][n:]) for i,a in enumerate(inner)}

def check(v,f,seams):
    charts=topology(v,f,seams);points=0;uv={}
    for corners,root,adj,inner,coords in charts:
        expected=direct(adj,inner,coords)
        for _ in range(1024):
            error=0
            for a in inner:
                p=tuple(sum(coords[b][k] for b in adj[a])/len(adj[a]) for k in range(2));error=max(error,math.dist(p,coords[a]));coords[a]=p
            if error<1e-8: break
        else: raise AssertionError('nonconvergence')
        for a in inner: assert math.dist(expected[a],coords[a])<3e-7;points+=1
        for c in corners:uv[c]=coords[root(c)]
        for c in corners[::3]:
            a,b,d=[uv[c+j] for j in range(3)];assert (b[0]-a[0])*(d[1]-a[1])-(b[1]-a[1])*(d[0]-a[0])>1e-9
    return len(charts),points

def grid(n,m,rng):
    v=[(x/n,y/m,.2*rng.random()) for y in range(m+1) for x in range(n+1)];f=[]
    for y in range(m):
        for x in range(n):
            a=y*(n+1)+x;b=a+1;c=a+n+1;d=c+1;f.extend([(a,b,d),(a,d,c)])
    return v,f

def reject(v,f,seams):
    try: topology(v,f,seams)
    except AssertionError:return
    raise AssertionError('invalid chart accepted')

def main():
    rng=random.Random(94);points=0
    for i in range(200):
        n=rng.randint(2,7);m=rng.randint(2,7);v,f=grid(n,m,rng);cut=rng.randint(1,n-1)
        seams={key(y*(n+1)+cut,(y+1)*(n+1)+cut) for y in range(m)}
        for marks,expected in [(set(),1),(seams,2)]:
            c,p=check(v,f,marks);assert c==expected;points+=p
    v=[(-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1),(-1,1,-1),(1,1,-1),(1,1,1),(-1,1,1)]
    f=[(0,1,2),(0,2,3),(4,7,6),(4,6,5),(0,4,5),(0,5,1),(1,5,6),(1,6,2),(2,6,7),(2,7,3),(3,7,4),(3,4,0)]
    seams={key(a,b) for t in f for a,b in zip(t,t[1:]+t[:1]) if math.dist(v[a],v[b])==2}
    assert check(v,f,seams)[0]==6;assert check(v,f,seams-{(0,1)})[0]==5;reject(v,f,set())
    # Cylindrical side, opened along one longitudinal seam.
    v=[(math.cos(i*math.tau/12),float(y),math.sin(i*math.tau/12)) for y in range(3) for i in range(12)]
    f=[]
    for y in range(2):
        for i in range(12):
            a=y*12+i;b=y*12+(i+1)%12;c=a+12;d=b+12;f.extend([(a,b,d),(a,d,c)])
    reject(v,f,set());assert check(v,f,{(0,12),(12,24)})[0]==1
    reject(v,[(0,1,12),(1,0,13),(0,1,14)],set());reject(v,[(0,1,12),(0,1,13)],set())
    print(f'[PASS] 400 warped grid charts; {points} interior nodes vs direct Dirichlet solve; cube merge, cylindrical seam, closed/nonmanifold/winding rejection')
if __name__=='__main__':main()
