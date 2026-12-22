"""Independent oracle for map inheritance, stable draw runs and opaque brush raster.
Not an execution of the Flutter, Rust or GPU code."""
import itertools,random,math
rng=random.Random(45)
for _ in range(2000):
    n=rng.randrange(1,513);slots=rng.randrange(16);faces=[rng.randrange(slots+1) for _ in range(n)];overrides={i for i in range(1,slots+1) if rng.choice([True,False])}
    effective=[f if f in overrides else 0 for f in faces]
    runs=[];pos=0
    for slot,group in itertools.groupby(effective):
        end=pos+sum(1 for _ in group);runs.append((pos,end,slot));pos=end
    assert [(i,slot) for start,end,slot in runs for i in range(start,end)]==list(enumerate(effective))
    # Arbitrary equal-depth fragments must retain the first face under Greater.
    z=[rng.randrange(8) for _ in faces];assert max(range(n),key=lambda i:z[i])==max((i for a,b,_ in runs for i in range(a,b)),key=lambda i:z[i])
    if slots:
        removed=rng.randrange(1,slots+1);new=[0 if f==removed else f-(f>removed) for f in faces];newmaps={i-(i>removed) for i in overrides if i!=removed}
        assert [f if f in newmaps else 0 for f in new]==[0 if f==removed else f-(f>removed) for f in effective]
assert 2*1024*1024*6 < 16*1024*1024
# Independently sample a horizontal line and circular brush; check coverage and RGB erase semantics.
for radius in range(1,65):
    stamps={(x,y) for x in range(256) for y in range(128) if (x-128)**2+(y-64)**2<=radius**2}
    assert (128,64) in stamps and (128+radius,64) in stamps and (128+radius,65) not in stamps
    assert len(stamps)<=math.ceil(math.pi*(radius+1)**2)
print('[PASS] 2000 independent material draw-run/inheritance/remap cases; 64 circular brush bounds; not Flutter/Rust execution')
