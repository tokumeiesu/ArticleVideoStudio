"""Independent legacy Bus379 reference; not Rust execution."""
import random, math
rng=random.Random(198)
# Compare delayed scheduling to direct legacy two-tap accumulation, varying block boundaries.
for _ in range(80):
    n=2048; frames=[(rng.uniform(-.1,.1),rng.uniform(-.1,.1)) for i in range(n)]
    taps=[(rng.randrange(1,24)*48,rng.random()*.45) for i in range(4)]
    direct=[list(f) for f in frames]
    for i,f in enumerate(frames):
        for delay,g in taps:
            if i+delay<n:
                for c in range(2):direct[i+delay][c]+=f[c]*g
    ring=[[0.,0.] for _ in range(24000+4096+1)];cursor=0;result=[];offset=0
    while offset<n:
        block=frames[offset:offset+rng.randrange(1,512)]
        for i,f in enumerate(block):
            for delay,g in taps:
                for c in range(2):ring[(cursor+i+delay)%len(ring)][c]+=f[c]*g
        for f in block:
            result.append([f[c]+ring[cursor][c] for c in range(2)])
            ring[cursor]=[0.,0.];cursor=(cursor+1)%len(ring)
        offset+=len(block)
    assert all(math.isclose(a,b,abs_tol=1e-12) for x,y in zip(result,direct) for a,b in zip(x,y))
print('[PASS] Bus379 independent wet-delay reference, 80 randomized block schedules')
