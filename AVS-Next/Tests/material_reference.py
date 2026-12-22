"""Independent material formula checks; not a shader or application execution."""
import math
import random

def shade(rgb,n,l,a,s,r,e,u=False):
    if u:return tuple(rgb)
    dot=lambda x,y:sum(a*b for a,b in zip(x,y))
    clamp=lambda x:max(0.,min(1.,x))
    d=clamp(dot(n,l));h=(l[0],l[1],l[2]+1);hl=math.hypot(*h)
    shine=s*clamp(dot(n,h)/hl)**(128-124*r) if s>0 and d>0 and hl>1e-6 else 0
    return tuple(math.floor(max(0,min(255,c*(a+(1-a)*d+e)+255*shine))+.5) for c in rgb)

rng=random.Random(40)
for i in range(2000):
    def unit():
        v=[rng.uniform(-1,1) for _ in range(3)];return [x/math.hypot(*v) for x in v]
    n,l=unit(),unit();rgb=[rng.randrange(256) for _ in range(3)];a,s,r,e=[rng.random() for _ in range(4)]
    old=tuple(math.floor(c*(a+(1-a)*max(0,min(1,sum(x*y for x,y in zip(n,l)))))+.5) for c in rgb)
    assert shade(rgb,n,l,a,0,.5,0)==old
    assert shade(rgb,n,l,a,s,r,e,True)==tuple(rgb)
    low=shade(rgb,n,l,a,s,0,e);high=shade(rgb,n,l,a,s,1,e)
    assert all(0<=x<=y<=255 for x,y in zip(low,high))
    assert all(x<=y for x,y in zip(shade(rgb,n,l,a,s,r,0),shade(rgb,n,l,a,s,r,1)))
assert shade([100,50,25],[0,0,1],[0,0,1],0,.5,.75,.2)==(248,188,158)
assert shade([100,50,25],[0,0,-1],[0,0,1],0,.5,.75,.2)==(20,10,5)
assert shade([100,50,25],[0,0,-1],[0,0,-1],0,1,.5,0)==(100,50,25)
print('PASS: 2000 independent material cases (legacy, unlit, roughness, emission), 3 analytic edge cases')
