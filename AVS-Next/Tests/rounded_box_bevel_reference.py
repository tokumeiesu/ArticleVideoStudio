"""Independent rounded-box geometry reference; not Rust or Dart execution."""
from itertools import product, combinations
from collections import Counter
import math, random

def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def unit(a):return tuple(x/math.sqrt(dot(a,a)) for x in a)
def geometry(lo,hi,r,n):
    v={};faces=[]
    for c in product((-1,1),repeat=3):
        for i in range(n+1):
            for j in range(n-i+1):
                w=(i,j,n-i-j);v[c,w]=tuple((hi[a]-r if c[a]>0 else lo[a]+r)+c[a]*r*w[a]/math.sqrt(dot(w,w)) for a in range(3))
    def poly(keys,normal):
        center=tuple(sum(v[k][a] for k in keys)/len(keys) for a in range(3));normal=unit(normal);u=unit(cross(normal,(1,0,0) if abs(normal[0])<.8 else (0,1,0)));w=cross(normal,u)
        keys=sorted(keys,key=lambda k:math.atan2(dot(sub(v[k],center),w),dot(sub(v[k],center),u)))
        faces.extend((keys[0],keys[i],keys[i+1]) for i in range(1,len(keys)-1))
    for a,s in product(range(3),(-1,1)):
        poly([k for k in v if k[0][a]==s and k[1][a]==n],tuple(s if i==a else 0 for i in range(3)))
    for a,b in combinations(range(3),2):
        for sa,sb in product((-1,1),repeat=2):
            for t in range(n):
                poly([k for k in v if k[0][a]==sa and k[0][b]==sb and k[1][a]+k[1][b]==n and k[1][b] in (t,t+1)],tuple(sa if i==a else sb if i==b else 0 for i in range(3)))
    for c in product((-1,1),repeat=3):
        def p(i,j):return (c,(i,j,n-i-j))
        for i in range(n):
            for j in range(n-i):
                poly([p(i,j),p(i+1,j),p(i,j+1)],c)
                if i+j+1<n:poly([p(i+1,j),p(i+1,j+1),p(i,j+1)],c)
    return v,faces
rng=random.Random(63);checked=0
for trial in range(12):
    lo=tuple(-rng.uniform(.6,1.4) for _ in range(3));hi=tuple(rng.uniform(.6,1.4) for _ in range(3));r=rng.uniform(.12,.45);d=tuple(b-a for a,b in zip(lo,hi));inner=tuple(x-2*r for x in d);limit=math.prod(inner)+2*r*sum(a*b for a,b in combinations(inner,2))+math.pi*r*r*sum(inner)+4*math.pi*r**3/3
    for n in range(1,9):
        v,faces=geometry(lo,hi,r,n);assert len(v)==4*(n+1)*(n+2) and len(faces)==8*n*n+24*n+12
        edges=Counter();dirs=Counter();volume=0;center=tuple((a+b)/2 for a,b in zip(lo,hi))
        for f in faces:
            a,b,c=map(v.get,f);normal=cross(sub(b,a),sub(c,a));assert dot(normal,normal)>1e-12 and dot(normal,sub(a,center))>0
            volume+=dot(a,cross(b,c))/6
            for x,y in zip(f,f[1:]+f[:1]):edges[tuple(sorted((x,y)))]+=1;dirs[tuple(sorted((x,y)))]+=1 if x<y else -1
        assert set(edges.values())=={2} and set(dirs.values())=={0};assert len(v)-len(edges)+len(faces)==2;assert 0<volume<=limit+1e-10
        if n==8:assert abs(volume-limit)/limit<.005
        checked+=1
print(f'[PASS] {checked} rounded box reference meshes; count, outward winding, closed edges, Euler and volume bounds')
