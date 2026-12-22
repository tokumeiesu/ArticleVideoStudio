"""Independent comparisons of the legacy C# note-search and endpoint-sweep/indexed port.
Does not compile or run Rust. Deterministic seed; includes overlaps, rests, drums and trims.
"""
from collections import defaultdict
import random
rng=random.Random(362)
def legacy(notes,events):
    notes=[list(n) for n in notes]
    for i,n in enumerate(notes):
        tr,ch,p,a,b=n
        if ch==9:continue
        pc={q for x,y,q in events if x<=a<y}
        if not pc:continue
        for v in sorted((x for x in range(128) if x%12 in pc),key=lambda x:(abs(x-p),x)):
            if not any(j!=i and t==tr and c==ch and k==v and u<b and w>a for j,(t,c,k,u,w) in enumerate(notes)):
                n[2]=v;break
    return notes
def indexed(notes,events):
    notes=[list(n) for n in notes];edges=sorted((t,q,d) for a,b,q in events for t,d in [(a,1),(b,-1)])
    counts=[0]*12;pos=0;masks=[set() for _ in notes]
    for t,i in sorted((n[3],i) for i,n in enumerate(notes)):
        while pos<len(edges) and edges[pos][0]<=t:
            _,q,d=edges[pos];counts[q]+=d;pos+=1
        masks[i]={q for q,v in enumerate(counts) if v>0}
    groups=defaultdict(set)
    for i,(tr,ch,p,a,b) in enumerate(notes):groups[tr,ch,p].add(i)
    for i,n in enumerate(notes):
        tr,ch,p,a,b=n
        if ch==9 or not masks[i]:continue
        for v in sorted((x for x in range(128) if x%12 in masks[i]),key=lambda x:(abs(x-p),x)):
            if not any(j!=i and notes[j][3]<b and notes[j][4]>a for j in groups[tr,ch,v]):
                if p!=v:groups[tr,ch,p].remove(i);groups[tr,ch,v].add(i);n[2]=v
                break
    return notes
for _ in range(500):
    notes=[];events=[]
    for _ in range(rng.randrange(1,80)):
        a=rng.randrange(16);notes.append([rng.randrange(2),rng.choice([0,1,9]),rng.randrange(128),a,a+rng.randrange(1,6)])
    for _ in range(rng.randrange(30)):
        a=rng.randrange(-5,22);b=a+rng.randrange(1,8);a,b=max(0,a),min(16,b)
        if b>a:events.append((a,b,rng.randrange(12)))
    assert legacy(notes,events)==indexed(notes,events)
assert indexed([[0,0,61,0,2],[0,0,60,0,2],[0,9,61,0,2]],[(0,2,0),(0,2,2)])==[[0,0,62,0,2],[0,0,60,0,2],[0,9,61,0,2]]
print('Chord-follow independent reference: 500 deterministic projects + collision/drum case agree')
