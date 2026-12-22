"""Independent math/reference checks, not execution of Rust or Flutter."""
import math, random
rng=random.Random(211)
for channels in (1,2):
    for a,b in ((1,1),(41,73),(73,41),(500,1),(500,500)):
        frames=25000; dry=[rng.uniform(-.5,.5) for _ in range(frames*channels)]
        taps=[a*48,b*48]; size=max(taps)+1; ring=[0.]*(size*channels)
        for i in range(frames):
            for ch in range(channels):
                k=i*channels+ch; ring[(i%size)*channels+ch]=dry[k]
                wet=sum(ring[((i-t)%size)*channels+ch]*w for t,w in zip(taps,(.45,.30)) if i>=t)
                direct=sum(dry[(i-t)*channels+ch]*w for t,w in zip(taps,(.45,.30)) if i>=t)
                assert abs(wet-direct)<1e-12
    # Fractional delay remains causal and bounded at every tested frame.
    for i in range(48000):
        for ch in range(channels):
            delay=576+144*math.sin(math.tau*.35*i/48000+ch*math.pi)
            assert 432<=delay<=720 and math.floor(delay)+1<1024
# Semitone-domain glide endpoints, independent of duration and direction.
for a,b in ((60,72),(72,60),(0,127),(127,0)):
    h=[440*2**((a+(b-a)*i/4800-69)/12) for i in range(4801)]
    assert math.isclose(h[0],440*2**((a-69)/12))
    assert math.isclose(h[-1],440*2**((b-69)/12))
    assert all((y-x)*(b-a)>=0 for x,y in zip(h,h[1:]))
print('[PASS] independent tone reference: 10 delay cases, chorus bounds, 4 glide endpoints')
