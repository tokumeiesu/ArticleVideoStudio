"""Independent numerical checks against legacy AudioDspFix33 and StudioDawDsp362.
No claim that Rust has run. Test the equations and ring scheduling used by the port.
"""
import math,random
random.seed(204)
N=12000; taps=(1427,2111,3163,4513); weights=(.35,.23,.16,.11)
src=[(random.uniform(-.6,.6),random.uniform(-.6,.6)) for _ in range(N)]
ring=[(0.,0.)]*(max(taps)+1);cursor=0;err=0.
for i,x in enumerate(src):
 a=[sum((src[i-d][ch^(j%2)] if i>=d else 0)*weights[j] for j,d in enumerate(taps)) for ch in range(2)]
 b=[sum(ring[(cursor-d)%len(ring)][ch^(j%2)]*weights[j] for j,d in enumerate(taps)) for ch in range(2)]
 err=max(err,*[abs(v-w) for v,w in zip(a,b)]);ring[cursor]=x;cursor=(cursor+1)%len(ring)
assert err==0
for hz in (80,250,1000,4000,12000):
 for db in (-12,-6,0,6,12):
  A=10**(db/40);w=2*math.pi*hz/48000;alpha=math.sin(w)/2;a0=1+alpha/A
  b0,b1,b2=(1+alpha*A)/a0,-2*math.cos(w)/a0,(1-alpha*A)/a0;a2=(1-alpha/A)/a0
  z=complex(math.cos(-w),math.sin(-w));H=(b0+b1*z+b2*z*z)/(1+b1*z+a2*z*z)
  assert abs(20*math.log10(abs(H))-db)<1e-8
  # roots of z^2 + b1*z + a2 must stay within unit circle
  root=complex(b1*b1-4*a2)**.5
  assert max(abs((-b1+root)/2),abs((-b1-root)/2))<1
attack=math.exp(-1/(.008*48000));release=math.exp(-1/(.12*48000));env=0.;threshold=10**(-18/20)
for i in range(4800):env=attack*env+(1-attack)*.5
assert .49<env<=.5 and .17<.5*(threshold/env)**.75<.19
for i in range(5760):env*=release
assert abs(env-.5/math.e)<1e-5
print('[PASS] independent legacy DSP: 12000 stereo tap frames, 25 EQ responses/stability cases, linked envelope')
