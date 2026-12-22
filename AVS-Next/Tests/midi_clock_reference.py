"""Independent legacy score clock / 120-BPM UST timing reference, NOT native code execution."""
from fractions import Fraction
import random,bisect,math
rng=random.Random(171)
for _ in range(5000):
 ppq=rng.choice([96,120,240,480,960,1920]);ticks=[0]+sorted(rng.sample(range(1,20000),rng.randrange(1,8)));us=[rng.randrange(200000,3000001) for _ in ticks]
 cumulative=[Fraction(0)]
 for i in range(1,len(ticks)):cumulative.append(cumulative[-1]+Fraction((ticks[i]-ticks[i-1])*us[i-1],ppq*1000000))
 a=rng.randrange(0,30000);b=a+rng.randrange(1,960)
 def sec(t):
  i=bisect.bisect_right(ticks,t)-1
  return cumulative[i]+Fraction((t-ticks[i])*us[i],ppq*1000000)
 def inv(s):
  i=bisect.bisect_right(cumulative,s)-1
  return ticks[i]+(s-cumulative[i])*ppq*1000000/us[i]
 assert inv(sec(a))==a and inv(sec(b))==b
 # Legacy Tick120 rounding, exact rational reference. Endpoint quantization is <= 0.5 ticks.
 q=lambda s:math.floor(s*960+Fraction(1,2))
 assert abs(Fraction(q(sec(a)),960)-sec(a))<=Fraction(1,1920)
 assert abs(Fraction(q(sec(b))-q(sec(a)),960)-(sec(b)-sec(a)))<=Fraction(1,960)
print('[PASS] 5000 independent source MIDI tempo / inverse / UST time cases (not Dart/Rust execution)')
