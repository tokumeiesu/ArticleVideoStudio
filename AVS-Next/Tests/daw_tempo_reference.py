# Independent PPQ/tempo conversion oracle, not execution of Dart or Rust.
from fractions import Fraction
import random
r=random.Random(170)
for i in range(5000):
 points=[(0,r.randint(20,300)),(r.randint(1,10000),r.randint(20,300))]
 a,b=points;delta=Fraction(round(60000000/a[1]),480000000);delta2=Fraction(round(60000000/b[1]),480000000)
 t=r.randint(0,20000);elapsed=min(t,b[0])*delta+max(0,t-b[0])*delta2
 recovered=elapsed/delta if elapsed<=b[0]*delta else b[0]+(elapsed-b[0]*delta)/delta2
 assert recovered==t
assert Fraction(1920,960)==2 and Fraction(480,480)==1
print('[PASS] DAW PPQ independent roundtrip 5000 cases (not Dart execution)')
