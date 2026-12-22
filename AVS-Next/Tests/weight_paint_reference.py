"""Independent mathematical checks; does not execute Dart."""
import random, math
rng=random.Random(100)
def distribute(row, joint, target, fallback=None):
    if abs(row.get(joint,0)-target)<1e-10:return row.copy()
    keep=sorted(((i,w) for i,w in row.items() if i!=joint),key=lambda t:(-t[1],t[0]))[:3 if target>0 else 4]
    if not keep and target<1:
        if fallback is None or fallback==joint:return row.copy()
        keep=[(fallback,1)]
    total=sum(w for _,w in keep)
    return ({joint:target} if target>0 else {}) | ({i:w*(1-target)/total for i,w in keep} if target<1 else {})
for _ in range(1500):
    ids=rng.sample(range(1,10),rng.randrange(1,5));raw=[rng.random()+.01 for i in ids];row=dict(zip(ids,[v/sum(raw) for v in raw]));joint=rng.randrange(1,10);target=rng.choice([0,1,rng.random()]);fallback=next(i for i in range(1,10) if i!=joint)
    out=distribute(row,joint,target,fallback);assert 1<=len(out)<=4 and all(0<w<=1 for w in out.values());assert abs(sum(out.values())-1)<1e-12;assert abs(out.get(joint,0)-target)<1e-9
    retained=[i for i in out if i!=joint and i in row]
    for i in retained:
        for j in retained:assert abs(out[i]*row[j]-out[j]*row[i])<1e-12
# Independent symmetry matching through exact integer lattice keys.
def pairs(v):
    raw=[]
    for x,y,z in v:
        a=[i for i,(a,b,c) in enumerate(v) if abs(a+x)<=1e-6 and abs(b-y)<=1e-6 and abs(c-z)<=1e-6];raw.append(a[0] if len(a)==1 else -1)
    return [j if j>=0 and raw[j]==i else -1 for i,j in enumerate(raw)]
for _ in range(300):
    v=[(x,y,0) for x in range(-3,4) for y in range(4) if rng.random()<.7];rng.shuffle(v)
    m=pairs(v);lookup={p:i for i,p in enumerate(v)};assert m==[lookup.get((-x,y,z),-1) for x,y,z in v]
assert pairs([(-1,0,0),(1,0,0),(1,0,0)])==[-1]*3
# Frozen snapshot smoothing: each vertex moves towards the original neighbor mean.
for _ in range(300):
    values=[rng.random() for i in range(12)];alpha=rng.random();out=[(1-alpha)*w+alpha*(values[(i-1)%12]+values[(i+1)%12])/2 for i,w in enumerate(values)];assert abs(sum(out)-sum(values))<1e-12;assert min(values)<=min(out)<=max(out)<=max(values)
# Orthographic overlap depth and smoothstep brush coverage.
for _ in range(300):
    t=rng.random();f=rng.random();s=rng.random();a=s*f*t*t*(3-2*t);assert 0<=a<=s*f+1e-15;assert abs(t*t*(3-2*t)-(1-(1-t)**2*(1+2*t)))<1e-12
print('[PASS] 1500 normalization, 300 symmetry, 300 snapshot smoothing, 300 falloff reference cases')
