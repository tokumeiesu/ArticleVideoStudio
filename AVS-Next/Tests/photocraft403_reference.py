"""Static wiring and independent RGB8 formula checks; not runtime shader execution."""
from pathlib import Path
import colorsys, math, random, struct
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/photo_adjustment.rs':['"hue_saturation" if','"exposure" if','"black_white" if','"posterize" if','"threshold" if','expanded_recipe403','"saturation" if','(0..=40400)','(0..=2000999)'],
 'Core/avs_core/src/gpu_composite.wgsl':['case 6u','case 7u','case 8u','case 9u','case 10u','fn hsl403','fn exposure403','fn gray403','fn poster403','fn threshold403','mix(rgb,corrected,p.rotation_fit.w)','*bg.a,bg.a'],
 'Tools/photo_tone402_source.frag':['hsl403(rgb,uTone.x,uTone.y)','exposure403(rgb.r','gray403(rgb,uTone.x,uTone.y)','poster403(rgb.r','threshold403(rgb,uTone.x)','mix(rgb,c,uOpacity)','*bg.a,bg.a'],
 'Flutter/lib/photocraft_document_adjustment.dart':['shaderMode','shaderValues','packWeights','色相・彩度（旧彩度）','slider(\'色相\'','slider(\'明度\'','slider(\'露光量\'','slider(\'オフセット\'','slider(\'ガンマ補正\'','レッド','マゼンタ','slider(\'階調数\'','slider(\'しきい値\''],
 'Flutter/lib/image_canvas.dart':['recipe.shaderMode.toDouble()','recipe.shaderValues','drawRange(start,i,depth,ui.Canvas(recorder))'],
 'Core/avs_core/src/gpu.rs':['expanded_adjustments403_pixels'],
 'Flutter/test/photo_color403_test.dart':['master hue shift in canvas lower group']}
for p,terms in checks.items():
 t=(ROOT/p).read_text()
 for s in terms:assert s in t,(p,s)
print('[PASS]',sum(map(len,checks.values())),'static connections')
rng=random.Random(403)
clamp=lambda x:max(0,min(1,x))
f32=lambda x:struct.unpack('f',struct.pack('f',x))[0]
for _ in range(1000):
 rgb=[rng.random() for i in range(3)];a=rng.randint(-180,180);s=rng.randint(-100,100);l=rng.randint(-100,100);b=(s+100)*201+l+100
 assert (int(f32(b))//201-100,int(f32(b))%201-100)==(s,l)
 c=[v+(1-v)*l/100 if l>0 else v*(1+l/100) for v in rgb];hi=max(c);lo=min(c);ll=(hi+lo)/2;d=hi-lo
 if d<1e-7:got=[ll]*3
 else:
  h=((c[1]-c[2])/d if hi==c[0] else (c[2]-c[0])/d+2 if hi==c[1] else (c[0]-c[1])/d+4)/6+a/360
  ss=d/max(1-abs(2*ll-1),1e-7);ss=clamp(ss/max(1-s/100,1/512) if s>0 else ss*(1+s/100));ch=(1-abs(2*ll-1))*ss
  got=[ll-ch/2+ch*clamp(abs(((h+phase)%1)*6-3)-1) for phase in (0,2/3,1/3)]
 h,ll,ss=colorsys.rgb_to_hls(*c);ss=clamp(ss/max(1-s/100,1/512) if s>0 else ss*(1+s/100));ref=colorsys.hls_to_rgb((h+a/360)%1,ll,ss)
 assert all(abs(x-y)<1e-7 for x,y in zip(got,ref))
for _ in range(1000):
 x=rng.randrange(256);n=rng.randint(2,255);assert math.floor(min(math.floor(x*n/256),n-1)*255/(n-1))==(x*n//256)*255//(n-1)
 c=[rng.randrange(256) for _ in range(3)];t=rng.randint(1,255);total=sum(v*w for v,w in zip(c,(30,59,11)));assert (total>100*t-50)==(total+49>=100*t)
 ev=rng.randint(-2000,2000);o=rng.randint(-1000,1000);g=rng.randint(10,999);b=(o+1000)*1000+g;assert (int(f32(b))//1000-1000,int(f32(b))%1000)==(o,g)
 v=x/255;lin=max(v**2.2*2**(ev/100)+o/1000,0);assert math.isclose(clamp(lin**(1/(2.2*g/100))),clamp((lin**(100/g))**(1/2.2)),abs_tol=1e-12)
 w=[rng.randint(-100,155) for _ in range(6)];a,b=[sum((w[j+i]+100)<<(8*i) for i in range(3)) for j in (0,3)];assert [((int(f32(a if i<3 else b))>>(8*(i%3)))&255)-100 for i in range(6)]==w
 hi=max(c);lo=min(c);mid=sum(c)-hi-lo;p=0 if c[0]>=c[1] and c[0]>=c[2] else 2 if c[1]>=c[2] else 4;q=1 if c[2]<=c[0] and c[2]<=c[1] else 3 if c[0]<=c[1] else 5
 gray=clamp((lo+(mid-lo)*w[q]/100+(hi-mid)*w[p]/100)/255);alpha=rng.random();opacity=rng.random();assert all(0<=((1-opacity)*v/255+opacity*gray)*alpha<=alpha for v in c)
print('[PASS] 1000 HSL + 1000 packed exposure, monochrome, posterize, threshold and alpha cases')
