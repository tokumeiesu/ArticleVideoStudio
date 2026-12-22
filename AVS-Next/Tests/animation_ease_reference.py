"""Independent legacy formula checks, not execution of Rust or Dart."""
import math
modes={'linear':lambda t:t,'step':lambda t:float(t>=1),'ease-in':lambda t:t*t,'ease-out':lambda t:1-(1-t)**2,'ease-in-out':lambda t:t*t*(3-2*t)}
for name,f in modes.items():
 assert f(0)==0 and f(1)==1
 prior=-1
 for i in range(1001):
  t=i/1000;v=f(t);assert 0<=v<=1 and v>=prior-1e-12;prior=v
  if name=='ease-in-out':assert math.isclose(v,1-f(1-t),abs_tol=1e-12)
assert modes['step'](.999)==0 and modes['ease-in'](.5)==.25 and modes['ease-out'](.5)==.75
print('[PASS] independent legacy segment reference: 5005 samples (not native tests)')
