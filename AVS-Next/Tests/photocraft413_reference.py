"""Static connection checks and independent numeric oracles, not native execution."""
from pathlib import Path
import random, bisect, math
from fractions import Fraction
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/photo_adjustment.rs':['"gradient_map" if','"channel_mixer" if','valid_gradient413','valid_mixer413','mixer_identity413','self.mode==16{15}','self.mode==17{16}','gradient_mixer_recipes_history413','SetPhotoAdjustmentMask'],
 'Core/avs_core/src/gpu.rs':['recipe.channels.map','curve_buffer.or(channel_buffer)','gradient_map_and_channel_mixer_pixels413'],
 'Core/avs_core/src/gpu_composite.wgsl':['case 15u','case 16u','gradient_map413','mixer_row413','0.3,0.59,0.11','src[j*2u+1u]','adjustment_mask404'],
 'Tools/photo_tone402_source.frag':['gradientMap413','mixerRow413','uMode>15.5','uMode>14.5','0.3,0.59,0.11','uMaskDensity'],
 'Flutter/lib/photocraft_document_adjustment.dart':['validGradient413','validMixer413','packMixer413','mixerIdentity413','colorOnly:true','出力チャンネル','モノクロ','逆方向','create_photo_channel_adjustment','edit_photo_channel_adjustment'],
 'Flutter/lib/photocraft_gradient_stops.dart':['this.colorOnly=false','values.length>=5','端点の位置は固定','onHorizontalDragCancel:cancelDrag'],
 'Flutter/lib/image_canvas.dart':['recipe.channelUniforms','shader.setFloat(13+j,channelValues[j])'],
 'Flutter/test/photo_gradient_mixer413_test.dart':['gradient and mixer canonical recipes','canvas gradient map and mixer pixels']}
for f,terms in checks.items():
 s=(ROOT/f).read_text()
 for term in terms:assert term in s,(f,term)
print('[PASS]',sum(map(len,checks.values())),'static connections')
clamp=lambda x:max(0,min(1,x))
pack=lambda v:(v[0]+200+401*(v[1]+200),v[2]+200+401*(v[3]+200))
unpack=lambda a,b:[a%401-200,a//401-200,b%401-200,b//401-200]
rng=random.Random(413)
# Float implementation vs exact rational interpolation, including reversed ramps.
def gradient(rgb,stops):
 t=sum(v*w for v,w in zip(rgb,[.3,.59,.11]))/255
 lo=stops[0]
 for hi in stops[1:]:
  if t<=hi[0]/255:
   f=(t-lo[0]/255)/((hi[0]-lo[0])/255)
   return [a+(b-a)*f for a,b in zip(lo[1],hi[1])]
  lo=hi
 return stops[-1][1]
for _ in range(1000):
 rgb=[rng.randrange(256) for _ in range(3)];pos=[0,*sorted(rng.sample(range(1,255),rng.randrange(4))),255];stops=[(p,[rng.randrange(256) for _ in range(3)]) for p in pos]
 t=Fraction(sum(v*w for v,w in zip(rgb,[30,59,11])),100);i=min(len(pos)-2,max(0,bisect.bisect_right(pos,t)-1));lo,hi=stops[i:i+2];f=(t-lo[0])/(hi[0]-lo[0]);ref=[a+(b-a)*f for a,b in zip(lo[1],hi[1])]
 assert max(abs(x-float(y)) for x,y in zip(gradient(rgb,stops),ref))<1e-9
 assert all(-1e-9<=v<=255+1e-9 for v in gradient(rgb,stops))
 assert all(abs(x-y)<1e-9 for x,y in zip(gradient([255-v for v in rgb],[(255-p,c) for p,c in reversed(stops)]),gradient(rgb,stops)))
print('[PASS] 1000 gradient maps: rational oracle, reversal and bounds')
for _ in range(1000):
 rgb=[rng.randrange(256) for _ in range(3)];rows=[[rng.randint(-200,200) for _ in range(4)] for _ in range(3)]
 for row in rows:
  a,b=pack(row);assert 0<=a<401*401 and 0<=b<401*401;assert unpack(a,b)==row
  w=unpack(a,b);f=clamp(sum(v/255*c/100 for v,c in zip(rgb,w[:3]))+w[3]/100)
  ref=clamp(Fraction(sum(v*c for v,c in zip(rgb,row[:3]))+255*row[3],25500));assert abs(f-float(ref))<1e-12
print('[PASS] 1000 channel mixers: signed encoding and rational oracle')
