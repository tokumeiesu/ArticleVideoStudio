"""Independent layout and face mapping oracle; not native/Dart execution."""
import random, struct
rng=random.Random(41)
for _ in range(2000):
    n=rng.randint(1,100); count=rng.randint(1,15)
    slots=[rng.randint(0,count) for _ in range(n)]
    i=rng.randrange(n); s=slots[i]
    split=slots+[s,s]; extrude=slots+[s]*6
    assert split[i]==s and split[-2:]==[s]*2 and extrude[-6:]==[s]*6
    chosen=sorted(rng.sample(range(n),rng.randint(0,n)))
    copied=slots+[slots[j] for j in chosen]; assert copied[n:]==[slots[j] for j in chosen]
    remove=rng.randint(1,count); remap=[0 if x==remove else x-1 if x>remove else x for x in slots]
    assert all(0<=v<count for v in remap) and all(remap[j]==0 for j in range(n) if slots[j]==remove)
    rgb=[rng.randint(0,255) for _ in range(3)]; params=[rng.random() for _ in range(3)]+[float(rng.randrange(2))]
    data=struct.pack('<37f',*([0.]*9+rgb+params+[0.,0.,1.]*3+[0.]*6+[0.,1.,0.]+[1.,1.5,0.])); assert len(data)==148
    assert struct.unpack_from('<3f',data,36)==tuple(rgb)
    assert max(abs(a-b) for a,b in zip(struct.unpack_from('<4f',data,48),params))<1e-7
print('[PASS] 2000 independent slot-remap/148-byte instance (unchanged 64-byte material prefix) layout cases (not implementation execution)')
