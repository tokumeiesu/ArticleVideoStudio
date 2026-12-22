"""Independent geometry references, not execution of Dart editor code."""
import math, random
from collections import Counter
rng=random.Random(66)
def cross(a,b,c): return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def area(v,f): return sum(cross(*(v[i] for i in t))*.5 for t in f)
def incidence(f):
    c=Counter((a,b) for t in f for a,b in zip(t,t[1:]+t[:1]));return {tuple(sorted((a,b))):c[a,b]+c[b,a] for a,b in c}
# Inset rectangles: exact offset, area conservation, winding, boundary edges.
for _ in range(500):
    w,h=rng.uniform(.1,3),rng.uniform(.1,3);d=rng.uniform(.001,min(w,h)*.49)
    v=[(0,0),(w,0),(w,h),(0,h),(d,d),(w-d,d),(w-d,h-d),(d,h-d)]
    f=[[4,5,6],[4,6,7]]
    for i in range(4):
        j=(i+1)%4;f.extend([[i,j,j+4],[i,j+4,i+4]])
    assert all(cross(*(v[i] for i in t))>0 for t in f)
    assert math.isclose(area(v,f),w*h,rel_tol=1e-12)
    assert math.isclose(area(v,f[:2]),(w-2*d)*(h-2*d),rel_tol=1e-12)
    assert sum(n==1 for n in incidence(f).values())==4
    assert len(v)-len(incidence(f))+len(f)==1
# Every split mask of an arbitrary positive triangle (7 x 200 cases).
for _ in range(200):
    v0=[(0.,0.),(rng.uniform(.2,3),0.),(rng.uniform(-1,3),rng.uniform(.2,3))]
    for mask in range(1,8):
        v=v0[:];mid=[None]*3
        for j in range(3):
            if mask&(1<<j):
                mid[j]=len(v);v.append(tuple((x+y)/2 for x,y in zip(v[j],v0[(j+1)%3])))
        k=mask.bit_count()
        if k==3:
            a,b,c=mid;f=[[0,a,c],[a,1,b],[c,b,2],[a,b,c]]
        elif k==1:
            j=next(i for i in range(3) if mid[i] is not None);a,b,c=j,(j+1)%3,(j+2)%3;x=mid[j];f=[[a,x,c],[x,b,c]]
        else:
            j=(mid.index(None)+1)%3;a,b,c=j,(j+1)%3,(j+2)%3;x,y=mid[j],mid[(j+1)%3];f=[[a,x,c],[x,y,c],[x,b,y]]
        assert len(f)==k+1 and all(cross(*(v[i] for i in t))>0 for t in f)
        assert math.isclose(area(v,f),area(v0,[[0,1,2]]),rel_tol=1e-12)
        assert sum(n==1 for n in incidence(f).values())==3+k
# Matching polygon caps and side bridge: oriented incidence and Euler sphere.
for n in range(3,33):
    a=list(range(n));b=list(range(n,2*n));f=[]
    for i in range(1,n-1):f.extend([[a[0],a[i+1],a[i]],[b[0],b[i],b[i+1]]])
    for i in range(n):
        j=(i+1)%n;f.extend([[a[i],a[j],b[j]],[a[i],b[j],b[i]]])
    c=Counter((x,y) for t in f for x,y in zip(t,t[1:]+t[:1]));assert all(k==1 and c[y,x]==1 for (x,y),k in c.items())
    assert 2*n-len(c)//2+len(f)==2
# Diagonal rotation keeps total area and four boundary edges.
for _ in range(200):
    v=[(0,0),(rng.uniform(.2,2),0),(rng.uniform(.2,2),1),(0,1)]
    a=[[0,1,2],[0,2,3]];b=[[1,2,3],[1,3,0]]
    assert math.isclose(area(v,a),area(v,b),rel_tol=1e-12)
    assert sum(k==1 for k in incidence(b).values())==4
print('[PASS] 500 inset rectangles; 1400 triangle split masks; 30 closed bridge rings; 200 diagonal rotations (independent reference)')
