"""Static source wiring and independent fractional-tent / lighting reference; not Dart execution."""
from pathlib import Path
import math, random
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_styles.dart':['class PhotoBevelSettings','photoBevelTent','Float64List(n+2*r)','sum+=a(x+r)-a(x-r+1)','sum+=b(j+r)-b(j-r+1)','photoInnerBevelPixels','depth=settings.depth*width','shade=(-gx*lx-gy*ly+se)','if(alpha[p]==0||selection[p]==0)continue','1-(1-base)*(1-tint):base*tint'],
 'Flutter/lib/photocraft_effect.dart':['final PhotoBevelSettings bevel','bevel:readBevel(m)',"if(mode=='bevel')'bevel':bevel.toJson()",'photoInnerBevelPixels(raw,w,h','settings:recipe.bevel,scale:scale'],
 'Core/avs_core/src/photo_effect.rs':['bevel:Option<BevelSettings>','struct BevelSettings','rename_all="camelCase"','(self.mode=="bevel")!=self.bevel.is_some()','bevel_recipe_roundtrip_and_bounds'],
 'Flutter/lib/photocraft_effect_dock.dart':['ベベルとエンボス','bevel=r.bevel','bevel:bevel','ベベルを初期化','previewBusy||!previewPending','Duration(milliseconds:90)','token>=previewBarrier','invalidatePreview();setState(()=>saving=true)','showEffectPreview&&r.valid','widget.onSave(result.png,r.toJson())'],
 'Flutter/lib/photocraft_chrome.dart':["c.requestPhotoFilter('bevel')"],
 'Flutter/lib/raster_docks.dart':["record?['original'] as String? ?? path",'b.saveEffect!(png,id,folder,rev,path,recipe)']}
for path,terms in checks.items():
 for term in terms: assert term in (ROOT/path).read_text(),(path,term)
print('[PASS]',sum(map(len,checks.values())),'static connections')
rng=random.Random(418)
def sliding(src,w):
 if w<=1:return src[:]
 n=len(src);half=w/2;r=math.ceil(half-.5);f=max(0,min(1,half-r+.5));mid=[0.]*(n+2*r)
 def a(i):return src[i] if 0<=i<n else 0.
 def b(i):return mid[i] if 0<=i<len(mid) else 0.
 s=sum(a(k-r) for k in range(-r+1,r))
 for j in range(len(mid)):
  x=j-r;mid[j]=(s+f*(a(x-r)+a(x+r)))/w;s+=a(x+r)-a(x-r+1)
 s=sum(b(k) for k in range(1,2*r));out=[]
 for x in range(n):
  j=x+r;out.append((s+f*(b(j-r)+b(j+r)))/w);s+=b(j+r)-b(j-r+1)
 return out
def direct(src,w):
 w=max(1,w);r=math.ceil((w-1)/2);a=[max(0,min(i+.5,w/2)-max(i-.5,-w/2))/w for i in range(-r,r+1)]
 k=[sum(a[j]*a[i-j] for j in range(len(a)) if 0<=i-j<len(a)) for i in range(2*len(a)-1)]
 return [sum(v*k[j-i+2*r] for j,v in enumerate(src) if 0<=j-i+2*r<len(k)) for i in range(len(src))]
for _ in range(1000):
 src=[rng.random() for _ in range(rng.randrange(1,50))];w=rng.uniform(0,64)
 for a,b in zip(sliding(src,w),direct(src,w)): assert abs(a-b)<1e-12,(a,b,w)
assert abs(sliding([1],2)[0]-.375)<1e-12
print('[PASS] 1000 fractional tent line comparisons (padded sliding versus convolution)')
for _ in range(1000):
 gx,gy=[rng.uniform(-10,10) for _ in range(2)];az=rng.uniform(0,2*math.pi);el=rng.uniform(0,math.pi/2);se=math.sin(el);ce=math.cos(el)
 shade=(-gx*math.cos(az)*ce+gy*math.sin(az)*ce+se)/math.sqrt(gx*gx+gy*gy+1);k=shade-se
 weight=max(0,min(1,k/max(.001,1-se) if k>0 else -k/max(.001,se)))
 base,tint,opacity,selection=[rng.random() for _ in range(4)]
 target=1-(1-base)*(1-tint) if k>0 else base*tint
 value=base+(target-base)*weight*opacity*selection
 assert -1-1e-12<=shade<=1+1e-12 and 0<=weight<=1 and 0<=value<=1
 assert (value>=base if k>0 else value<=base)
print('[PASS] 1000 independent lighting / blend bounds cases')
