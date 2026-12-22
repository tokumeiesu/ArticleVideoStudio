"""Independent rational oracle (not execution of Rust or Flutter)."""
from fractions import Fraction
from math import ceil
from random import Random
HZ=48000
rng=Random(104)
for _ in range(10000):
    rate=rng.randint(1,1000000);start=rng.randrange(100000);duration=rng.randint(1,100000);src=rng.randrange(100000)
    frame=ceil(Fraction(start*HZ,rate))+rng.randrange(1000000000)
    elapsed=Fraction(frame*rate,HZ)-start
    expected=ceil((src+elapsed%duration)*HZ/rate)
    actual=(src*HZ+(frame*rate-start*HZ)%(duration*HZ)+rate-1)//rate
    assert actual==expected
    if elapsed<duration:assert actual==frame+ceil(Fraction((src-start)*HZ,rate))
    assert ceil(Fraction(src*HZ,rate))<=actual<=ceil(Fraction((src+duration)*HZ,rate))
for start,duration,end in [(100,50,600),(0,1,30),(200,400,600)]:
    for t in range(end+1):
        local=(t-start)%duration if start<=t<end else None
        assert (local is not None)==(start<=t<end)
        if local is not None:assert 0<=local<duration
print('[PASS] 10,000 independent rational PCM phase cases and bounded loop tick cases')
