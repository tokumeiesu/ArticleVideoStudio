"""Static connections and independent numeric oracles, not native shader execution."""
from pathlib import Path
import colorsys, math, random
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/photo_adjustment.rs':['"vibrance" if','"color_balance" if','valid_balance412','balance_lut412','self.mode==15','self.a==1','balance_and_vibrance_recipe_history412','SetPhotoAdjustmentMask'],
 'Core/avs_core/src/gpu.rs':['recipe.curve_lut()','curve_buffer.or(channel_buffer)','balance_and_legacy_vibrance_pixels412'],
 'Core/avs_core/src/gpu_composite.wgsl':['fn vibrance412','case 14u','srgb_decode412','srgb_encode412','0.5001','0.288','case 13u','adjustment_mask404'],
 'Flutter/lib/photocraft_document_adjustment.dart':['validBalance412','balanceTables412','balanceImage412','balanceSettings','balanceRange','輝度を保持','自然な彩度（旧方式）','選択した階調を初期化','create_photo_channel_adjustment','edit_photo_channel_adjustment','色温度・色かぶり補正は未対応'],
 'Flutter/lib/image_canvas.dart':['balanceImage412(recipe)','curveImage411(recipe.points!)','shader.setImageSampler(2,curveImage??lower)'],
 'Tools/photo_tone402_source.frag':['vec3 vibrance412','uMode>13.5','srgbDecode412','srgbEncode412','0.5001','0.288','uMaskDensity'],
 'Flutter/test/photo_balance412_test.dart':['balance and legacy vibrance recipes','canvas color balance and legacy vibrance pixels']}
for f,terms in checks.items():
 s=(ROOT/f).read_text()
 for term in terms: assert term in s,(f,term)
print('[PASS]',sum(map(len,checks.values())),'static connections')
clamp=lambda v:max(0.,min(1.,v))
q=lambda v:math.floor(clamp(v)*255+.5)
def params(tones,preserve,c):
 s,m,h=(r[c] for r in tones)
 if preserve: return (max(tones[0])-s)/255,1-(h-min(tones[2]))/255,2**((m-(max(tones[1])+min(tones[1]))/2)/100)
 return max(-s,0)/255,1-max(h,0)/255,2**((m+(s+h)/2)/100)
def balance(v,b,w,g,bezier=False):
 if v>=w:return 1.
 if v<=b:return 0.
 u=(v-b)/(w-b);e=1/g
 j=min(1.,2*(2**g)**(1/(e-1))) if g>1 else 0.
 if j<=0 or u>=j:return u**e
 t=u/j;p=j**e;d=e*j**(e-1);slope=2**g
 if bezier:
  # Equivalent cubic with endpoints and tangents, evaluated by de Casteljau.
  a=[0.,j*slope/3,p-j*d/3,p]
  for n in (3,2,1):a=[a[i]*(1-t)+a[i+1]*t for i in range(n)]
  return clamp(a[0])
 return clamp((t**3-2*t*t+t)*j*slope+(3*t*t-2*t**3)*p+(t**3-t*t)*j*d)
rng=random.Random(412)
for _ in range(1000):
 tones=[[rng.randint(-100,100) for _ in range(3)] for _ in range(3)];preserve=rng.choice([False,True])
 for c in range(3):
  p=params(tones,preserve,c)
  for x in (0,255,rng.randrange(256),rng.randrange(256)):
   assert abs(balance(x/255,*p)-balance(x/255,*p,bezier=True))<1e-10
for preserve in (False,True):
 for c in range(3):assert [q(balance(i/255,*params([[0]*3]*3,preserve,c))) for i in range(256)]==list(range(256))
assert q(balance(155/255,*params([[0,0,0],[0,0,0],[100,0,0]],False,0)))==255
print('[PASS] 1000 color balance settings: Hermite vs Bezier oracle, neutral and endpoint fixtures')
def decode(x):return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4
def encode(x):return x*12.92 if x<=.0031308 else 1.055*x**(1/2.4)-.055
def vibrance(rgb,v,s,oracle=False):
 c=list(map(decode,rgb));mx=max(c);mn=min(c);d=mx-mn
 if mx>0 and d>1e-9 and v:
  h,t,_=colorsys.rgb_to_hsv(*c) if oracle else (( ((c[1]-c[2])/d if mx==c[0] else (c[2]-c[0])/d+2 if mx==c[1] else (c[0]-c[1])/d+4)/6)%1,1-mn/mx,mx)
  shape=t*(1-t)*(2-t+t*t)*mx*max(0,1-mx)
  if v<0:
   a=-v;ts=t*(1-a/4)*(1-a+a*t*(1+t)/2);vs=mx-a*shape
  else:
   deg=h*360;skin=1 if deg<=30 else (45-deg)/15 if deg<45 else (deg-300)/60 if deg>=300 else 0
   a=v*(1-skin)+.64*v**1.6*skin
   boost=(.5001*a+.0887*a*a)*t**.4374*(1-t)**.7573*math.exp((-.8113+.5154*a+2.8026*(1-t))*max(0,1-mx))
   ts=min(1,t*(1+boost));vs=mx+v/4*shape
  if oracle:c=colorsys.hsv_to_rgb(h,ts,vs)
  else:
   m=vs*(1-ts);c=[m+(x-mn)*(vs-m)/d for x in c]
 gray=.288*c[0]+.712*c[1]
 return [encode(clamp(gray+(1+s)*(x-gray))) for x in c]
for _ in range(1000):
 rgb=[rng.randrange(256)/255 for _ in range(3)];v,s=[rng.randint(-100,100)/100 for _ in range(2)]
 a=vibrance(rgb,v,s);b=vibrance(rgb,v,s,True)
 assert max(abs(x-y) for x,y in zip(a,b))<1e-10
 assert all(-1e-9<=x<=1+1e-9 for x in a)
 assert [q(x) for x in vibrance(rgb,0,0)]==[q(x) for x in rgb]
assert [q(x) for x in vibrance([1,0,0],0,-1)]==[146]*3
for x in range(256):assert [q(y) for y in vibrance([x/255]*3,1,-1)]==[x]*3
print('[PASS] 1000 legacy vibrance settings: HSV reconstruction oracle, neutral and saturation fixtures')
