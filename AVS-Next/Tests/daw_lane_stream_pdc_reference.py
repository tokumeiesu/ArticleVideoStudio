"""Independent pull-scheduler oracle; not an execution of Flutter or Rust."""
from collections import deque
from itertools import product

def run(n,chains):
    raw=[deque() for _ in chains];captured=0;peak=0
    def source(i,k):
        nonlocal captured,peak
        while len(raw[i])<k:
            count=min(n-captured,1024);assert count>0
            for q in raw:q.extend(range(captured,captured+count))
            captured+=count;peak=max(peak,max(map(len,raw)));assert peak<=200000
        return [raw[i].popleft() for _ in range(k)]
    def stage(src,d):
        ring=deque([None]*d);ready=deque();fed=offset=produced=read=0
        def pull(k):
            nonlocal fed,offset,produced,read
            assert 0<k<=1024 and read+k<=n
            while len(ready)<k:
                assert offset<n+d
                count=min(n-fed,256);block=src(count) if count else []
                assert len(block)==count;fed+=count
                for j,v in enumerate(block+[None]*(256-count)):
                    ring.append(v);wet=ring.popleft()
                    if d<=offset+j<d+n:
                        assert wet==produced;ready.append(wet);produced+=1
                offset+=256;assert len(ready)<=1280
            read+=k
            return [ready.popleft() for _ in range(k)]
        return pull
    outputs=[]
    for i,chain in enumerate(chains):
        f=lambda k,i=i:source(i,k)
        for d in chain:f=stage(f,d)
        outputs.append(f)
    for at in range(0,n,1024):
        count=min(1024,n-at)
        for f in outputs:assert f(count)==list(range(at,at+count))
    assert captured==n and all(not q for q in raw)
    return peak

if __name__=='__main__':
    cases=0;peak=0
    for n,chains in product((1,17,255,256,257,481,1024,1025,4801,16385),(((0,),(273,)),((273,511),(17,)),((0,273,0),(511,),(256,)),((48000,),(0,)))):
        peak=max(peak,run(n,chains));cases+=1
    for chains in (((48000,)*4,(0,)),((0,),(48000,)*4)):
        peak=max(peak,run(200257,chains));cases+=1
    print(f'[PASS] lane streaming PDC: {cases} aligned chain/boundary cases; maximum queued {peak} frames/lane (independent reference)')
