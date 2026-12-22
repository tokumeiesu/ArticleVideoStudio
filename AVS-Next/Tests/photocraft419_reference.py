"""Static wiring plus independent affine and compositing references, not Dart execution."""
from pathlib import Path
import math, random
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_styles.dart':["this.style='inner'","if(style!='inner')'style':style","emboss?(size*scale/2).ceilToDouble()","lighting(settings.style=='pillow'?-1:1)","final back=wo*(1-a),total=a+back","front*a+ex*back","if(settings.style!='inner')"],
 'Core/avs_core/src/photo_effect.rs':['default_bevel_style','is_inner_bevel','"inner"|"outer"|"emboss"|"pillow"'],
 'Flutter/lib/photocraft_effect_dock.dart':["value:bevel.style","'outer':'ベベル（外側）'","'pillow':'ピローエンボス'","bevel.copyWith(style:v!)"],
 'Flutter/lib/photo_layer_transform.dart':['flippedPixels','horizontal?-sx:sx','horizontal?sy:-sy','forward(anchor)-next.forward(anchor)','sx.sign*(sx.abs()*fx)','sy.sign*(sy.abs()*fy)'],
 'Flutter/lib/image_canvas.dart':['void _flipSelectedPixels419','_liftedBounds!.center','_transformRevision!=widget.revision',"value:'flip_h'","value:'flip_v'","'flip_horizontal':()=>_flipSelectedPixels419(true)","'flip_vertical':()=>_flipSelectedPixels419(false)",'photoWarpSelection416(lifted,bounds,path.getBounds(),pose)'],
 'Flutter/lib/photocraft_chrome.dart':["s.writable&&!s.playing&&c.can('flip_horizontal')","s.writable&&!s.playing&&c.can('flip_vertical')"],
 'Flutter/lib/photocraft_smart_contents.dart':["controls.run('flip_horizontal')","controls.run('flip_vertical')"],
}
for f,terms in checks.items():
 for t in terms: assert t in (root/f).read_text(),(f,t)
print('PASS',sum(map(len,checks.values())),'source connections')
r=random.Random(419)
for _ in range(1000):
 sx,sy=r.uniform(.05,16),r.uniform(.05,16);az=r.uniform(-math.pi,math.pi);c,s=math.cos(az),math.sin(az)
 a,b,x,y=[r.uniform(-100,100) for _ in range(4)];tx,ty=r.uniform(-100,100),r.uniform(-100,100)
 def f(x,y,sx,sy,tx,ty):return (tx+c*x*sx-s*y*sy,ty+s*x*sx+c*y*sy)
 for horizontal in (True,False):
  X,Y=(-sx,sy) if horizontal else (sx,-sy)
  p=f(a,b,sx,sy,tx,ty);q=f(a,b,X,Y,tx,ty);t,u=tx+p[0]-q[0],ty+p[1]-q[1]
  v=f(x,y,X,Y,t,u);w=f(2*a-x if horizontal else x,y if horizontal else 2*b-y,sx,sy,tx,ty)
  assert math.dist(v,w)<1e-9
print('PASS 2000 independent reflection/pivot cases')
for _ in range(1000):
 a,base,inner,outer,wi,wo=[r.random() for _ in range(6)]
 front=base+(inner-base)*wi;back=wo*(1-a);total=a+back
 direct=(front*a+outer*back)/total
 assert 0<=total<=1 and a<=total and 0<=direct<=1
 assert abs(direct-(front*(a/total)+outer*(back/total)))<1e-12
 assert abs((front*a+outer*0)/a-front)<1e-12
print('PASS 1000 independent source-over coverage cases')
