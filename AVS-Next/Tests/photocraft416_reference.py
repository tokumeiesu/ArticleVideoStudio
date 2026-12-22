"""Static connection and independent numerical checks; not Dart execution."""
from pathlib import Path
import math, random
root=Path(__file__).resolve().parents[1]
checks={
'Flutter/lib/photo_bicubic416.dart':['const a=-.75','far(1+t),near(t),near(1-t),far(2-t)','wx[i]*wy[j]','if(sy<0||sy>=h)continue','if(sx<0||sx>=w)continue','final factor=alpha/a','clamp(0.0,alpha)','result[out+3]=alpha.round()','photoBicubicRegion416'],
'Flutter/lib/photo_pixel_transform.dart':['photoWarpSelection416','pose.inverse(p)','-.5','selectionBounds.inflate','photoBicubicRegion416(corners,w,h)','ui.ImageByteFormat.rawRgba','compute(photoWarpBicubic416','ui.PixelFormat.rgba8888','if(warped!=null)','canvas.drawImageRect(warped,src,bounds','BlendMode.clear'],
'Flutter/lib/image_canvas.dart':['await photoWarpSelection416(lifted,bounds,path.getBounds(),pose)','if(!current())return;','quality:FilterQuality.none,warped:warped','finally{warped.dispose();}','await save(data.buffer.asUint8List','バイキュービック（確定時）'],
'Flutter/test/photocraft416_test.dart':['integer translation','fractional bicubic','region clips','cardinal samples']}
for f,terms in checks.items():
 s=(root/f).read_text()
 for t in terms:assert t in s,(f,t)
print('[PASS]',sum(map(len,checks.values())),'static connections')
a=-.75
# Reference using piecewise distance kernel, compared to expanded polynomial.
def kernel(x):
 x=abs(x)
 if x<=1:return 1-2.25*x*x+1.25*x**3
 if x<2:return -.75*(x-1)*(x-2)**2
 return 0

def weights(t):
 near=lambda x:(a+2)*x*x*x-(a+3)*x*x+1
 far=lambda x:a*(x*x*x-5*x*x+8*x-4)
 return [far(1+t),near(t),near(1-t),far(2-t)]
rng=random.Random(416)
for _ in range(1000):
 t=rng.random();w=weights(t)
 assert max(abs(v-kernel(t-i)) for i,v in zip((-1,0,1,2),w))<1e-12
 assert abs(sum(w)-1)<1e-12
 assert max(abs(x-y) for x,y in zip(w,reversed(weights(1-t))))<1e-12
print('[PASS] 1000 Keys kernel oracle checks')
# 2D premultiplied resample, compare separable convolution and tensor product.
for _ in range(1000):
 x,y=rng.random(),rng.random();wx,wy=weights(x),weights(y)
 c=[rng.random() for _ in range(3)];p=[[rng.randrange(256) for i in range(4)] for j in range(4)]
 data=[[[v*c0 for c0 in c]+[v] for v in r] for r in p]
 actual=[sum(data[j][i][k]*wx[i]*wy[j] for j in range(4) for i in range(4)) for k in range(4)]
 expected=[sum(sum(data[j][i][k]*kernel(x-(i-1)) for i in range(4))*kernel(y-(j-1)) for j in range(4)) for k in range(4)]
 assert max(abs(v-w) for v,w in zip(actual,expected))<1e-9
 if actual[3]>0:
  alpha=min(255,actual[3]);rgb=[max(0,min(alpha,v*alpha/actual[3])) for v in actual[:3]]
  assert all(0<=v<=alpha for v in rgb)
  assert max(abs(v/alpha-c0) for v,c0 in zip(rgb,c))<1e-9
print('[PASS] 1000 premultiplied tensor-product/overshoot oracle checks')
