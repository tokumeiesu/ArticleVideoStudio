"""Independent reference checks, not Rust/Flutter execution."""
import math, hashlib, random
r=random.Random(196)
# IIR denominator poles remain strictly within the unit circle.
for _ in range(2000):
    w=2*math.pi*r.uniform(20,20000)/48000;q=.707+8*r.uniform(0,.9);a=math.sin(w)/(2*q);a1=-2*math.cos(w)/(1+a);a2=(1-a)/(1+a)
    discriminant=complex(a1*a1-4*a2)**.5
    assert abs((-a1+discriminant)/2)<1 and abs((-a1-discriminant)/2)<1
# Compare bounded ring and direct dry sample history.
for channels in (1,2):
    frames=10000;dry=[r.uniform(-.7,.7) for _ in range(frames*channels)];ring=[0.]*(4514*channels);delays=[1427,2111,3163,4513];weights=[.35,.23,.16,.11]
    for i in range(frames):
        for ch in range(channels):ring[(i%4514)*channels+ch]=dry[i*channels+ch]
        for ch in range(channels):
            a=sum(dry[(i-d)*channels+(ch+j)%channels]*weights[j] for j,d in enumerate(delays) if i>=d)
            b=sum(ring[((i-d)%4514)*channels+(ch+j)%channels]*weights[j] for j,d in enumerate(delays) if i>=d)
            assert a==b
# Git blob header uses byte length and NUL separator.
assert hashlib.sha1(b'blob 6\0hello\n').hexdigest()=='ce013625030ba8dba906f756967f9e9ca394464a'
print('[PASS] independent filter stability (2000 cases), ring/dry-history equality (30000 samples), Git blob reference')
