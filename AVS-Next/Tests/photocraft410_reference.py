"""Static wiring and independent RGB8 channel-first tone oracle, not native execution."""
from pathlib import Path
import math, random, runpy
root=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/photo_adjustment.rs':['channels:Option<[[i32;2];3]>','fn with_channels','out.push_str("/rgb")','r=r.with_channels(channels)?','previous.channels.is_none()||recipe.channels.is_some()','channel_recipes_mask_and_history410'],
 'Core/avs_core/src/lib.rs':['CreatePhotoChannelAdjustment','EditPhotoChannelAdjustment','with_channels(channels)?','expected_revision==self.revision'],
 'Core/avs_core/src/gpu.rs':['recipe.shader_mode().to_le_bytes()','RGB adjustment parameters','channel_buffer.as_ref().unwrap_or(&canvas.dest)','rgb_channels_before_master410'],
 'Core/avs_core/src/gpu_composite.wgsl':['case 11u','case 12u','levels402(levels_params410(rgb.r,src[0],src[1]))','curves402(curves_params410(rgb.b,src[4],src[5]))','*bg.a,bg.a','adjustment_mask404'],
 'Flutter/lib/photocraft_document_adjustment.dart':['channelSettings[channel]=(a,b)','channelSettings.sublist(1)','create_photo_channel_adjustment','edit_photo_channel_adjustment','parts.length!=10','PhotoAdjustmentMask.parse([...parts.take(3)','すべてのチャンネルを初期化','レッド','グリーン','ブルー'],
 'Flutter/lib/image_canvas.dart':['recipe.channelUniforms','shader.setFloat(13+j'],
 'Tools/photo_tone402_source.frag':['uniform vec2 uRed','uniform vec2 uGreen','uniform vec2 uBlue','levels(channelLevels410(rgb.r,uRed))','curves(channelCurves410(rgb.b,uBlue))','uOpacity*mask404'],
 'Flutter/test/photo_channels410_test.dart':['RGB channel recipes and mask coexist','channel levels canvas shader matches channel then master']}
for path,terms in checks.items():
 s=(root/path).read_text()
 for term in terms: assert term in s,(path,term)
print('[PASS]',sum(map(len,checks.values())),'static connections')
ref=runpy.run_path(str(root/'Tests/photocraft402_reference.py'))
whole=ref['whole'];gamma_ratio=ref['gamma_ratio'];gamma_direct=ref['gamma_direct'];closed=ref['curve_closed'];oracle=ref['spline_oracle']
rng=random.Random(410)
def levels(v,p,fn):
 a,b=p; black=a&255; white=b//1000;g=b%1000/100;ob=(a>>8)&255;ow=a>>16
 return whole((ob+whole(fn(whole((whole(v)*255-black)/(white-black)),g))*(ow-ob))/255)
def random_levels():
 black=rng.randrange(255);white=rng.randrange(black+1,256);ob=rng.randrange(256);ow=rng.randrange(ob,256);g=rng.randrange(10,1000)
 return black|(ob<<8)|(ow<<16),white*1000+g
def random_curve():
 x1,x2=sorted(rng.sample(range(1,255),2));return [(0,0),(x1/255,rng.randrange(256)/255),(x2/255,rng.randrange(256)/255),(1,1)]
# Compare independently solved composite ramps, with quantization between the channel and master.
for _ in range(1000):
 master=random_levels();channels=[random_levels() for _ in range(3)];rgb=[rng.randrange(256)/255 for _ in range(3)]
 for x,ch in zip(rgb,channels):
  a=levels(levels(x,ch,gamma_ratio),master,gamma_ratio);b=levels(levels(x,ch,gamma_direct),master,gamma_direct)
  assert abs(a-b)<=1/255+1e-10
  alpha=rng.random();weight=rng.random()*rng.random();out=(x*(1-weight)+a*weight)*alpha;assert 0<=out<=alpha
for _ in range(1000):
 master=random_curve();channels=[random_curve() for _ in range(3)];rgb=[rng.randrange(256)/255 for _ in range(3)]
 for x,ch in zip(rgb,channels):
  a=whole(closed(whole(closed(x,ch)),master));b=whole(oracle(whole(oracle(x,ch)),master))
  assert abs(a-b)<=1/255+1e-10
# Non-commutative known fixture. R: 128 -> 255 -> 255; G/B: 128 -> 128 -> 85.
master=(64|(255<<16),255100);red=(255<<16,128100);identity=(255<<16,255100)
assert [round(255*levels(levels(128/255,ch,gamma_ratio),master,gamma_ratio)) for ch in [red,identity,identity]]==[255,85,85]
assert levels(levels(128/255,master,gamma_ratio),red,gamma_ratio)!=1
print('[PASS] 1000 Levels and 1000 Curves RGB channel-first cases, alpha and noncommutative fixture')
