"""Source wiring and independent math reference only; not Dart or Rust execution."""
from pathlib import Path
import math,random
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_styles.dart':['photoStylePixels','_distance(alpha,w,h,false)','_distance(alpha,w,h,true)','_tent(alpha,w,h','outer*(1-a)','front*a+rgb[c]*back','total*255','photoTiledPixels425'],
 'Flutter/lib/photocraft_effect.dart':['photoStylePixels(raw,w,h','recipe.styleSize*scale','recipe.maskDabs','maskDabs.length<=2048','budget>128*1024*1024','raw[i+3]*(1-recipe.strength*(1-coverage))'],
 'Core/avs_core/src/photo_effect.rs':['rename="styleColor"','rename="maskDabs"','self.mask_dabs.len()<=2048','style_and_brush_mask_bounds'],
 'Flutter/lib/photocraft_effect_dock.dart':['maskStamp(p)','maskDabs.removeRange','maskPainting','stylePosition','newStage(type)','widget.onSave(result.png,r.toJson())'],
 'Flutter/lib/photocraft_chrome.dart':['レイヤースタイル','レイヤーマスク','ドロップシャドウ…','c.requestPhotoFilter(entry.$1)'],
 'Flutter/lib/raster_docks.dart':["contextItem('style'","contextItem('mask'","now.select(id,false);b.controls.requestPhotoFilter"],
}
for path,terms in checks.items():
 for term in terms:assert term in (ROOT/path).read_text(),(path,term)
print('[PASS]',sum(map(len,checks.values())),'static checks')
rng=random.Random(394)
# Independent brute-force distance vs a lower envelope reference in two passes.
def edt(f):
 v=[0];z=[-math.inf,math.inf]
 for q in range(1,len(f)):
  def cross(j):return (f[q]+q*q-f[j]-j*j)/(2*(q-j))
  s=cross(v[-1])
  while len(v)>1 and s<=z[-2]:v.pop();z.pop(-2);s=cross(v[-1])
  v.append(q);z.insert(-1,s)
 k=0;out=[]
 for q in range(len(f)):
  while z[k+1]<q:k+=1
  out.append((q-v[k])**2+f[v[k]])
 return out
for _ in range(300):
 w,h=rng.randint(1,10),rng.randint(1,10);points=[(x,y) for y in range(h) for x in range(w) if rng.random()<.3]
 if not points:points=[(0,0)]
 f=[[0 if (x,y) in points else 10**12 for x in range(w)] for y in range(h)]
 rows=list(map(edt,f));cols=[edt([rows[y][x] for y in range(h)]) for x in range(w)]
 for y in range(h):
  for x in range(w):assert cols[x][y]==min((x-a)**2+(y-b)**2 for a,b in points)
for _ in range(1000):
 a,outer,inner,color,front=[rng.random() for _ in range(5)]
 back=outer*(1-a);total=a+back
 assert a<=total<=1+1e-12
 v=((front+(color-front)*inner)*a+color*back)/total
 assert min(front,color)-1e-12<=v<=max(front,color)+1e-12
 original=rng.randrange(256);m=255;weight=rng.random();m=round(m*(1-weight));hidden=round(original*m/255);m=round(m+(255-m)*weight);restored=round(original*m/255)
 assert 0<=hidden<=restored<=original
print('[PASS] 300 independent distance cases and 1000 alpha / mask cases')
