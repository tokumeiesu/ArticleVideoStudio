"""Source wiring and independent finite-support seam model, not Dart execution."""
from pathlib import Path
import random, math, re
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_tiles425.dart':['tileSide=1024','top=math.max(0,y-halo)','endY=math.min(h,bottom+halo)','left=math.max(0,x-halo)','endX=math.min(w,right+halo)','pixels.setRange','mask.setRange','out.setRange','result.length!=pixels.length','Uint8List(raw.length)'],
 'Flutter/lib/photocraft_filters.dart':['photoTiledPixels425(raw,w,h,mask,halo:k.length~/2','_photoConvolution425','_blurChannel(raw,w,h,3,k)'],
 'Flutter/lib/photocraft_styles.dart':['photoTiledPixels425(raw,w,h,selection','2*(size/2).ceil()+distance.ceil()+3','2*size.ceil()+2*settings.soften.ceil()+8','_photoStyleTile425','_photoBevelTile425'],
 'Flutter/lib/image_canvas.dart':['gradient_delete','_deleteGradientStop425','_gradientSelectedIdentity425==_gradientIdentity425()','selectedGradientStop425:_selectedStop425'],
 'Flutter/lib/main.dart':["c.can('gradient_delete')",'LogicalKeyboardKey.backspace',"c.run('gradient_delete')"],
 'Flutter/test/photocraft425_tiles_test.dart':['halo tiles reproduce untiled','actual style worker accepts more than 8388608 pixels','const w=4097,h=2048'],
}
for f,terms in checks.items():
 s=(root/f).read_text()
 for term in terms:assert term in s,(f,term)
for f in ['photocraft_styles.dart','photocraft_filters.dart','photocraft_effect_dock.dart']:
 s=(root/'Flutter/lib'/f).read_text()
 assert not re.search(r'8\s*\*\s*1024\s*\*\s*1024|8388608|8_388_608|839万',s),f
print('PASS',sum(map(len,checks.values())),'static tile / delete connections and old cap removal')
r=random.Random(425)
def tiled(raw,w,h,side,halo,render):
 out=[None]*(w*h)
 for y in range(0,h,side):
  bottom=min(h,y+side);top=max(0,y-halo);end_y=min(h,bottom+halo)
  for x in range(0,w,side):
   right=min(w,x+side);left=max(0,x-halo);end_x=min(w,right+halo);tw=end_x-left;th=end_y-top
   tile=[raw[j*w+i] for j in range(top,end_y) for i in range(left,end_x)]
   vals=render(tile,tw,th)
   for j in range(y,bottom):
    for i in range(x,right):out[j*w+i]=vals[(j-top)*tw+i-left]
 assert None not in out
 return out

def axis(a,w,h,k,horizontal,clamp):
 radius=len(k)//2;out=[]
 for y in range(h):
  for x in range(w):
   total=0
   for j,weight in enumerate(k):
    xx=x+(j-radius if horizontal else 0);yy=y+(0 if horizontal else j-radius)
    if clamp:xx=max(0,min(w-1,xx));yy=max(0,min(h-1,yy))
    if 0<=xx<w and 0<=yy<h:total+=a[yy*w+xx]*weight
   out.append(total)
 return out
for _ in range(70):
 w,h=r.randint(10,32),r.randint(10,32);side=r.randint(3,11);radius=r.randint(0,4);dx,dy=r.randint(-5,5),r.randint(-5,5)
 a=[r.randrange(256) for _ in range(w*h)];k=[r.randint(1,9) for _ in range(2*radius+1)]
 def blur(a,w,h):return axis(axis(a,w,h,k,True,True),w,h,k,False,True)
 assert tiled(a,w,h,side,radius,blur)==blur(a,w,h)
 def shadow(a,w,h):
  for _ in range(2):a=axis(axis(a,w,h,k,True,False),w,h,k,False,False)
  return [a[(y+dy)*w+x+dx] if 0<=x+dx<w and 0<=y+dy<h else 0 for y in range(h) for x in range(w)]
 assert tiled(a,w,h,side,2*radius+max(abs(dx),abs(dy))+1,shadow)==shadow(a,w,h)
print('PASS 140 independent convolution / shifted tent tile seam cases')
# Truncated distance ramps depend only on nearby silhouette and real image edges.
for _ in range(90):
 w,h=r.randint(8,22),r.randint(8,22);side=r.randint(3,8);radius=r.randint(1,6);a=[r.randrange(2) for _ in range(w*h)]
 def ramp(a,w,h):
  fg=[(i%w,i//w) for i,v in enumerate(a) if v];bg=[(i%w,i//w) for i,v in enumerate(a) if not v];out=[]
  for y in range(h):
   for x in range(w):
    inside=a[y*w+x];candidates=bg if inside else fg
    d=min([radius*radius]+[(x-i)**2+(y-j)**2 for i,j in candidates]);d=math.sqrt(d)
    if inside:d=min(d,x+1,w-x,y+1,h-y)
    out.append(d if inside else -d)
  return out
 assert tiled(a,w,h,side,radius+1,ramp)==ramp(a,w,h)
print('PASS 90 independent truncated distance-field seam cases')
# Enumerate full-size tile geometry above the former cap, without allocating a raster.
for w,h in [(4097,2048),(6000,4000),(7680,4320),(8192,4096),(12000,8000)]:
 assert w*h>8*1024*1024
 coverage=0
 for y in range(0,h,1024):
  for x in range(0,w,1024):
   right,bottom=min(w,x+1024),min(h,y+1024);coverage+=(right-x)*(bottom-y)
   assert min(w,right+168)-max(0,x-168)<=1360
   assert min(h,bottom+168)-max(0,y-168)<=1360
 assert coverage==w*h
print('PASS 5 large-image geometry cases (not real raster execution)')
