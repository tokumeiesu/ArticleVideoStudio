"""Static integration and independent numerical reference tests (not Dart/Rust execution)."""
import math,random
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_live_gradient.dart':['class PhotoGradientSampler',"'linear'=>","'radial'=>","'angle'=>","'reflected'=>","'diamond'=>",'if(overlay&&raw[i+3]==0)continue','if(!overlay)out[i+3]','selection[p]==0||strength==0'],
 'Flutter/lib/photocraft_effect.dart':['...photoGradientModes','photoGradientPixels(raw,w,h','gradientShape','gradientEndOpacity','gradientReverse'],
 'Flutter/lib/photocraft_effect_dock.dart':['gradientTo=r.gradientTo',"'gradientFill':'グラデーション塗りつぶし'",'photoGradientModes.contains(type)','gradientScale=v','gradientOpacityStops=opacities'],
 'Flutter/lib/main.dart':['addPhotoGradientLayer()=>guarded','session?.writable==true&&!running&&imageFolder==id','addGradientLayer:addPhotoGradientLayer',"'gradient':recipe.toJson()","'rendered_path':rendered.path",'rasterControls.requestPhotoFilter(\'gradientFill\')'],
 'Flutter/lib/photocraft_chrome.dart':['新規塗りつぶしレイヤー','b.addGradientLayer!()','gradientOverlay'],
 'Flutter/lib/raster_docks.dart':['gradientLayer(Json layer)',':editable&&gradientLayer(l)?()=>editGradient(s,l):null',"case 'gradient_edit':editGradient"],
 'Core/avs_core/src/lib.rs':['gradient:Option<photo_effect::Recipe>','gradient.is_some()==rendered_path.is_some()','gradient fill must match document dimensions','photo_effect::set(&mut p,&node_id,&path,rendered,recipe)?;'],
 'Core/avs_core/src/photo_effect.rs':['"gradientFill"|"gradientOverlay"','is_gradient_fill','gradient_fill_creation_is_atomic_and_reeditable','default_gradient_shape'],
}
for path,terms in checks.items():
 s=(ROOT/path).read_text()
 for term in terms: assert term in s,(path,term)
print('[PASS]',sum(map(len,checks.values())),'static integration checks')

def t(x,y,w,h,angle,scale,shape,offset=(0,0)):
 rad=math.radians(angle);dx=x+.5-w*(.5+offset[0]);dy=y+.5-h*(.5+offset[1]);c=math.cos(rad);s=math.sin(rad)
 a=dx*c-dy*s;b=dx*s+dy*c
 chord=max(1,min(w/max(abs(c),1e-6),h/max(abs(s),1e-6)))*scale
 radius=max(1,math.hypot(c*w,s*h))*scale/2
 corner=(c-s)/2
 raw={'linear':(a-corner)/chord+.5,'reflected':abs(a-corner)/(chord/2),'radial':math.hypot(dx,dy)/radius,'diamond':(abs(a)+abs(b))/radius,'angle':(rad-math.atan2(-dy,dx))/math.tau%1}[shape]
 return max(0,min(1,raw))
rng=random.Random(396)
for _ in range(1000):
 w=rng.randint(2,1000);h=rng.randint(2,1000);x=rng.randrange(w);y=rng.randrange(h)
 assert abs(t(x,y,w,h,0,1,'linear')-x/w)<1e-12
 assert abs(t(x,y,w,h,90,1,'linear')-(1-y/h))<1e-12
 assert abs(t(x,y,w,h,0,1,'reflected')-abs(2*x/w-1))<1e-12
 assert abs(t(x,y,w,h,0,1,'radial')-min(1,2*math.hypot(x+.5-w/2,y+.5-h/2)/w))<1e-12
 assert abs(t(x,y,w,h,0,1,'diamond')-min(1,2*(abs(x+.5-w/2)+abs(y+.5-h/2))/w))<1e-12
 for shape in ['linear','radial','angle','reflected','diamond']:
  val=t(x,y,w,h,rng.uniform(0,360),rng.uniform(.01,10),shape,(rng.uniform(-1,1),rng.uniform(-1,1)))
  assert 0<=val<=1
for _ in range(1000):
 a=rng.random();strength=rng.random();coverage=rng.random();end=rng.random();u=rng.random();old=rng.random();new=rng.random()
 weight=strength*coverage*(1+(end-1)*u);total=weight+a*(1-weight)
 assert a-1e-12<=total<=1+1e-12
 assert min(old,new)-1e-12<=old+(new-old)*weight<=max(old,new)+1e-12
 if total: assert min(old,new)-1e-12<=(new*weight+old*a*(1-weight))/total<=max(old,new)+1e-12
print('[PASS] 1000 geometry and 1000 alpha/ramp reference cases')
