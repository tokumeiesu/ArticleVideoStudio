"""Static integration plus independent mathematical reference; no Dart/Rust execution."""
from pathlib import Path
import math,random
ROOT=Path(__file__).resolve().parents[1]
def read(name):return (ROOT/name).read_text()
checks={
 'Core/avs_core/src/photo_effect.rs':['stages:Vec<Recipe>','(1..=8).contains','r.mode!="stack"','#[serde(default','original_size(&original)','stack_recipe_legacy_and_bounds'],
 'Flutter/lib/photocraft_effect.dart':["mode=='stack'",'stages.length<=8','photoEffectPixels(result,w,h,stage,scale:scale)','photoFilterPixels(raw,w,h,photoEffectCoverage'],
 'Flutter/lib/photocraft_effect_dock.dart':['stages.removeAt(selected)','stages.insert(to,item)','stages[selected]=current','widget.initialMode','widget.onSave(result.png,r.toJson())'],
 'Flutter/lib/photocraft_filters.dart':['photoGaussianKernel','_blurChannel(raw,w,h,3,k)','raw[i+3]/255','mixedAlpha','_hash(x,y,c','mask[p]/255*strength'],
 'Flutter/lib/photocraft_chrome.dart':["requestPhotoFilter('blur')","requestPhotoFilter('noise')","requestPhotoFilter('sharpen')",'SubmenuButton'],
 'Flutter/lib/raster_docks.dart':['takePhotoFilterRequest','initialMode:initialMode'],
 'Flutter/lib/photocraft_tone.dart':['scale:scale','_toneInWorker(raw,sw,sh,lut,mask,effect,factor)'],
}
for path,terms in checks.items():
 for term in terms:assert term in read(path),(path,term)
print('[PASS]',sum(map(len,checks.values())),'static integration checks')
rng=random.Random(393)
for _ in range(500):
 sigma=rng.uniform(.5,10);r=math.ceil(3*sigma);k=[math.exp(-j*j/(2*sigma*sigma)) for j in range(-r,r+1)];k=[v/sum(k) for v in k]
 assert abs(sum(k)-1)<1e-12 and k==k[::-1]
 alpha=rng.randrange(256);b=rng.randrange(256);color=rng.randrange(256);blurcolor=rng.randrange(256);t=rng.random()
 a=alpha*(1-t)+b*t
 if a>1e-6:
  value=(color*alpha*(1-t)+blurcolor*b*t)/a
  assert min(color,blurcolor)-1e-9<=value<=max(color,blurcolor)+1e-9
for _ in range(100):
 # Direct 2D convolution versus independent separable reference on tiny images.
 w,h=rng.randrange(1,6),rng.randrange(1,6);sigma=rng.uniform(.5,2);r=math.ceil(3*sigma)
 k=[math.exp(-j*j/(2*sigma*sigma)) for j in range(-r,r+1)];k=[v/sum(k) for v in k]
 src=[[rng.random() for x in range(w)] for y in range(h)]
 clamp=lambda x,n:max(0,min(n-1,x))
 horiz=[[sum(k[j+r]*src[y][clamp(x+j,w)] for j in range(-r,r+1)) for x in range(w)] for y in range(h)]
 for y in range(h):
  for x in range(w):
   sep=sum(k[j+r]*horiz[clamp(y+j,h)][x] for j in range(-r,r+1))
   direct=sum(k[j+r]*k[i+r]*src[clamp(y+j,h)][clamp(x+i,w)] for j in range(-r,r+1) for i in range(-r,r+1))
   assert abs(sep-direct)<1e-12
print('[PASS] 500 kernel/alpha and 100 separability independent cases')
