"""Independent mathematical reference, not shader or Rust execution."""
import math, random, struct
rng=random.Random(38)
f32=lambda x:struct.unpack('<f',struct.pack('<f',x))[0]
assert 960*4%256==0
count=0
for perspective in (False,True):
 for _ in range(1000):
  zs=[rng.uniform(-math.sqrt(108),math.sqrt(108)) for _ in range(3)]
  w=[rng.random() for _ in range(3)];w=[x/sum(w) for x in w]
  depth=[1/(16-z) if perspective else z for z in zs]
  mapped=[z if perspective else .5+z/32 for z in depth]
  assert all(0<x<1 for x in mapped)
  a=sum(x*y for x,y in zip(w,depth));b=sum(x*y for x,y in zip(w,map(f32,mapped)))
  assert abs(b-(a if perspective else .5+a/32))<4e-8
  # Stable depth ordering for distinct, non-near-tie samples.
  other=rng.uniform(min(mapped),max(mapped));
  if abs(b-other)>1e-6:assert (b>other)==((a if perspective else .5+a/32)>other)
  count+=1
for x in range(256):assert round(f32(x/255)*255)==x
print(f'[PASS] independent depth mapping {count} cases, 256 color values and aligned row pitch; not GPU execution')
