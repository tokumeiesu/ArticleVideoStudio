"""Avalonia-style header and side/bottom drop zone reference, independent of Flutter."""
import random
def zone(x,y,w,h):
    if w<=0 or h<=0 or x< -3 or x>w+3 or y< -3 or y>h+3:return None
    if y<=48:return 'tab'
    edge=min(48,max(24,w*.22))
    if x<=edge:return 'left'
    if x>=w-edge:return 'right'
    if y>=h-min(36,h*.16):return 'bottom'
    return None
rng=random.Random(182)
for _ in range(5000):
    w=rng.uniform(240,2000);h=rng.uniform(220,1000)
    assert zone(0,24,w,h)==zone(w,24,w,h)==zone(w/2,24,w,h)=='tab'
    assert zone(12,h/2,w,h)=='left' and zone(w-12,h/2,w,h)=='right'
    assert zone(w/2,h-1,w,h)=='bottom' and zone(w/2,h/2,w,h) is None
    assert zone(w+4,24,w,h) is None
print('[PASS] 5000 independent header/edge/free-body drop cases (Python oracle)')
