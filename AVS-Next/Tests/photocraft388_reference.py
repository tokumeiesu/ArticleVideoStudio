"""Static connection checks and independent reference fixtures, not Dart execution."""
from pathlib import Path
from collections import deque
import random,math
root=Path(__file__).resolve().parents[1]
def read(name):return (root/name).read_text(encoding='utf8')
c=read('Flutter/lib/image_canvas.dart');b=read('Flutter/lib/photocraft_bucket.dart');ui=read('Flutter/lib/photocraft_chrome.dart');host=read('Flutter/lib/main.dart')
checks=['ui.Gradient.linear' in c,'ui.Gradient.radial' in c,'gradientPreview' in c,'distance<4' in c,'math.atan2' in c,'compute(photoBucket' in c,'token==_loadToken&&epoch==_controls.projectEpoch' in c,'rawStraightRgba' in c,'if(mask!=null&&mask[i]==0)' in b,'queue=Uint32List(n)' in b,'gradientGroup()' in ui,'shiftG' in host,'gradientTool' in host,'bucketContiguous' in ui,'widget.controls.brushTool' in read('Flutter/lib/composite_paint.dart')]
assert all(checks),[i for i,v in enumerate(checks) if not v]
print(f'[PASS] {len(checks)} static connection checks')
r=random.Random(388)
for _ in range(500):
 w,h=11,9; n=w*h; px=[r.randrange(3) for i in range(n)];mask=[r.random()>.2 for i in range(n)];seed=r.randrange(n);eligible={i for i in range(n) if px[i]==px[seed] and mask[i]};
 def neighbors(i):return [j for j in (i-1 if i%w else -1,i+1 if i%w<w-1 else -1,i-w,i+w) if 0<=j<n]
 seen={seed}&eligible; q=deque(seen)
 while q:
  for j in neighbors(q.popleft()):
   if j in eligible and j not in seen:seen.add(j);q.append(j)
 # Independent fixed-point expansion gives same connected component.
 other={seed}&eligible
 while True:
  nxt=other|{j for i in other for j in neighbors(i) if j in eligible}
  if nxt==other:break
  other=nxt
 assert seen==other
for _ in range(500):
 a=r.random();d=r.random();f=r.randrange(256);bg=r.randrange(256);back=d*(1-a);total=a+back
 if total:assert 0<=round((f*a+bg*back)/total)<=255
 dx,dy=r.uniform(-100,100),r.uniform(-100,100);angle=round(math.atan2(dy,dx)/(math.pi/4))*math.pi/4
 assert abs(math.sin(4*angle))<1e-10
print('[PASS] 1000 independent fill/connectivity, alpha and snap fixtures')
