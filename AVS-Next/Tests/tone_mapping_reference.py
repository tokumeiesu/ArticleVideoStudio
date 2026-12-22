"""Independent scalar and sky-ray checks; not a Rust/Dart/WGSL runtime test."""
import math,random,struct
rng=random.Random(92)
def transfer(x):
 x=max(0,min(1,x));return 12.92*x if x<=.0031308 else 1.055*x**(1/2.4)-.055
def tone(x,ev,mode):
 x=max(x,0)*2**ev
 return transfer(x/(1+x) if mode==1 else x*(2.51*x+.03)/(x*(2.43*x+.59)+.14) if mode==2 else x)
# Exposure is applied before compression, legacy clipping unchanged, and response monotone.
for mode in range(3):
 for i in range(1000):
  x=10**rng.uniform(-6,5);ev=rng.uniform(-8,8)
  assert 0<=tone(x,ev,mode)<=1+1e-12
  assert tone(x,ev,mode)<=tone(2*x,ev,mode)+1e-12
  assert abs(tone(x,ev,mode)-tone(x*2**ev,0,mode))<1e-12
  if mode==0: assert tone(x,0,mode)==transfer(x)
  if mode==1:
   y=x*2**ev;assert abs(tone(x,ev,mode)-transfer(1-1/(1+y)))<1e-12
  if mode==2:
   y=x*2**ev;assert abs(tone(x,ev,mode)-transfer((2.51*y*y+.03*y)/(2.43*y*y+.59*y+.14)))<1e-12
# Independent inverse projection: all camera rays intersect the virtual image plane at the sample pixel.
for i in range(1000):
 x,y=rng.uniform(0,960),rng.uniform(0,540);p=((x-480)/1472,(270-y)/1472,-1);l=math.sqrt(sum(v*v for v in p));d=[v/l for v in p]
 assert abs(sum(v*v for v in d)-1)<1e-12
 assert abs(480-1472*d[0]/d[2]-x)<1e-10
 assert abs(270+1472*d[1]/d[2]-y)<1e-10
for mode in range(3):
 for background in (False,True):
  packed=struct.unpack('<f',struct.pack('<f',mode+4*background))[0]
  assert int(packed)%4==mode and (packed>=4)==background
print('[PASS] 3000 tone/exposure comparisons; 1000 sky projection checks; six packed settings')
