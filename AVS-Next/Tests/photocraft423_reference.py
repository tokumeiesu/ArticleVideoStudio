"""Static source connections and independent straight-facet reference, not Dart execution."""
from pathlib import Path
import random, math
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_styles.dart':["this.technique='smooth'", "['smooth','chiselHard','chiselSoft']", "if(technique!='smooth')'technique':technique", "technique:technique??this.technique",'photoBevelChiselRamp','photoBevelChiselHeight','threshold:.5/255','inside[p]-.5','outside[p] - 0.5',"settings.technique=='smooth'","settings.technique=='chiselSoft'",'chiselSize/(2*width)','photoBevelTent(height,w,h,math.max(1.0,size/4))','emboss||!smooth'],
 'Core/avs_core/src/photo_effect.rs':['default_bevel_technique','is_smooth_bevel','technique:String','"smooth"|"chiselHard"|"chiselSoft"','r["bevel"]["technique"]=json!("invalid")'],
 'Flutter/lib/photocraft_effect_dock.dart':['value:bevel.technique',"'chiselHard':'シゼルハード'","'chiselSoft':'シゼルソフト'",'bevel.copyWith(technique:v!)'],
 'Flutter/lib/photocraft_effect.dart':['settings:recipe.bevel,scale:scale'],
 'Flutter/test/photocraft423_test.dart':['chisel straight edge','all chisel styles render']}
for f,terms in checks.items():
 for t in terms: assert t in (root/f).read_text(),(f,t)
print('PASS',sum(map(len,checks.values())),'source connections')
# Reference the published source ramp on opaque straight edges. Compare with
# independently derived slopes/intercepts, not the Dart implementation.
def clamp(x,lo=0,hi=1):return max(lo,min(hi,x))
def ramp(style,s,d,soft):
 di=max(d,0);do=max(-d,0);r=s+1
 if style=='outer':
  if do<=0:return (s+2)/r
  return 1-clamp((do+.5)/r) if soft else clamp((s+1.5-do)/r,0,(s+2)/r)
 if style in ('emboss','pillow'):return .5+.5*clamp(di/(s/2+.5)) if di>0 else .5-.5*clamp(do/(s/2+.5))
 return clamp((di+(1.5 if soft else .5))/r,0,(s+2)/r if soft else 1) if di>0 else 0
rng=random.Random(423)
for _ in range(1000):
 s=rng.randint(1,64);d=rng.randint(-80,80)+.5
 for soft in (False,True):
  # Analytic straight edge profiles at pixel centres.
  a=0 if d<0 else min(s+2 if soft else s+1,d+(1.5 if soft else .5))/(s+1)
  b=(s+2)/(s+1) if d>0 else max(0,(s+.5+d if soft else s+1.5+d)/(s+1))
  c=clamp(.5+d/(s+1))
  for style,expected in [('inner',a),('outer',b),('emboss',c),('pillow',c)]:
   assert math.isclose(ramp(style,s,d,soft),expected,abs_tol=1e-12)
print('PASS 8000 independent straight-edge facet formula comparisons')
