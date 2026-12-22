"""Independent stateful bus reference, not a Rust execution test."""
import random, math
rng=random.Random(224)
N=6000
TAPS=(1427,2111,3163,4513); WEIGHTS=(.35,.23,.16,.11)
src=[[(rng.uniform(-.12,.12),rng.uniform(-.12,.12)) for _ in range(N)] for _ in range(2)]
def rv(x):
 return [[.78*f[c]+sum(x[i-d][c^(j%2)]*WEIGHTS[j] for j,d in enumerate(TAPS) if i>=d) for c in range(2)] for i,f in enumerate(x)]
def ring_rv(x,block):
 ring=[[0.,0.] for _ in range(max(TAPS)+1)];at=0;result=[]
 for base in range(0,len(x),block):
  for f in x[base:base+block]:
   result.append([.78*f[c]+sum(ring[(at-d)%len(ring)][c^(j%2)]*WEIGHTS[j] for j,d in enumerate(TAPS)) for c in range(2)])
   ring[at]=f;at=(at+1)%len(ring)
 return result
# Two lanes feed child bus, both send to a return -> child -> parent -> MAIN.
wet=[[sum(src[k][i-d][c]*send*w for k,send in enumerate((.5,.25)) for d,w in ((480,.45),(960,.3)) if i>=d) for c in range(2)] for i in range(N)]
ret=rv(wet)
child=[[src[0][i][c]+src[1][i][c]+ret[i][c]*.8 for c in range(2)] for i in range(N)]
expected=[[v*.5*.25 for v in f] for f in rv(child)]
for block in (1,17,127,256,1024,4096,6000):
 ring=[[0.,0.] for _ in range(24000+block+1)];cursor=0;delayed=[]
 for base in range(0,N,block):
  count=min(block,N-base)
  for k,send in enumerate((.5,.25)):
   for i,f in enumerate(src[k][base:base+count]):
    for d,w in ((480,.45),(960,.3)):
     at=(cursor+i+d)%len(ring)
     for c in range(2):ring[at][c]+=f[c]*send*w
  for _ in range(count):
   delayed.append(ring[cursor]);ring[cursor]=[0.,0.];cursor=(cursor+1)%len(ring)
 r=ring_rv(delayed,block)
 combined=[[src[0][i][c]+src[1][i][c]+r[i][c]*.8 for c in range(2)] for i in range(N)]
 result=[[v*.5*.25 for v in f] for f in ring_rv(combined,block)]
 assert all(math.isclose(a,b,abs_tol=1e-12) for x,y in zip(result,expected) for a,b in zip(x,y))
# Nonlinear compressor must see the sum, not each lane separately.
a=math.exp(-1/(.008*48000));threshold=10**(-18/20)
def comp(x):
 env=0.;out=[]
 for v in x:
  env=a*env+(1-a)*v;out.append(v*(threshold/env)**.75 if env>threshold else v)
 return out
combined=comp([.6]*4096);separate=[2*x for x in comp([.3]*4096)]
assert combined[-1]<separate[-1] and combined[0]==separate[0]
print('[PASS] bus graph reference: 6000 stereo frames, 7 block schedules, nested return/group FX and post-sum compression')
