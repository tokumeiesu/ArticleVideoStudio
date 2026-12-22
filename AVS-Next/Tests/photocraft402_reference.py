"""Static wiring plus independent natural-spline, quantized levels and alpha oracles; not native shader execution."""
from pathlib import Path
import math,random
ROOT=Path(__file__).resolve().parents[1]
checks={
'Core/avs_core/src/photo_adjustment.rs':['"levels" if valid_levels','"curves" if valid_curves','fn valid_levels','fn valid_curves','255<<16,255100','a/256<b/256'],
'Core/avs_core/src/gpu_composite.wgsl':['fn levels402','fn levels_gamma402','fn curves402','case 4u','case 5u','p.blend_flags.w == 2u','*bg.a,bg.a','mix(rgb,corrected,p.rotation_fit.w)'],
'Flutter/lib/photocraft_document_adjustment.dart':['packLevels','packPoint','bool get nonlinear','double tone(double v)','gammaTone','_PhotoAdjustmentDialog','_PhotoToneGraph','onPanUpdate','expected_revision','入力 黒','出力 白'],
'Flutter/lib/image_canvas.dart':['!photoAdjustmentPath(l.path)&&!images.containsKey(l.path)','drawRange(start,i,depth,ui.Canvas(recorder))','picture.toImageSync(960,540)','shader.setImageSampler(0,lower)','shader.setFloat(8','drawRange(i+1,end,depth,canvas)','_toneReady','_toneError'],
'Tools/photo_tone402_source.frag':['uniform sampler2D uImage','FlutterFragCoord()','gammaTone','vec3(curves','*bg.a,bg.a','mix(rgb,c,uOpacity)'],
'Flutter/pubspec.yaml':['shaders/photo_tone402.frag'],
'Flutter/lib/raster_docks.dart':['Text(recipe.summary)'],
'Flutter/lib/photocraft_chrome.dart':['photoAdjustmentSupported(e.$1)']}
for p,terms in checks.items():
 text=(ROOT/p).read_text()
 for t in terms:assert t in text,(p,t)
print('[PASS]',sum(map(len,checks.values())),'static connections')
rng=random.Random(402)
clamp=lambda x:max(0,min(1,x))
whole=lambda x:math.floor(clamp(x)*255+.5)/255

def gamma_ratio(u,g):
 c=1/g;q=2.2
 if g<=1 or u<=0:return u**c
 a=2**g;join=((1-c/q)/(a*(1-1/q)))**(1/(1-c))
 if join<=0 or u>=join:return u**c
 return a*u-(a*join-join**c)*(u/join)**q

def gamma_direct(u,g):
 c=1/g;q=2.2
 if g<=1:return u**c
 a=2**g;join=((1-c/q)/(a*(1-1/q)))**(1/(1-c))
 if u>=join or join<=0:return u**c
 den=join**q
 if den==0:return u**c
 b=(a*join-join**c)/den
 return a*u-b*u**q

def curve_closed(x,pts):
 x1,y1=pts[1];x2,y2=pts[2];h0=x1;h1=x2-x1;h2=1-x2
 r1=6*((y2-y1)/h1-y1/h0);r2=6*((1-y2)/h2-(y2-y1)/h1)
 d1=2*(h0+h1);d2=2*(h1+h2);det=d1*d2-h1*h1;m=[0,(r1*d2-h1*r2)/det,(d1*r2-h1*r1)/det,0]
 i=next(i for i in range(3) if x<=pts[i+1][0]);lo,yl=pts[i];hi,yh=pts[i+1];h=hi-lo;t=(x-lo)/h;s=1-t
 return s*yl+t*yh+((s*s*s-s)*m[i]+(t*t*t-t)*m[i+1])*h*h/6

def spline_oracle(x,pts):
 # Thomas tridiagonal solve as in PhotoCraft, independent of closed 2x2 expression.
 n=len(pts);c=[0.]*n;d=[0.]*n;m=[0.]*n
 for i in range(1,n-1):
  h0=pts[i][0]-pts[i-1][0];h1=pts[i+1][0]-pts[i][0]
  a=h0/6;b=(h0+h1)/3;cc=h1/6;r=(pts[i+1][1]-pts[i][1])/h1-(pts[i][1]-pts[i-1][1])/h0
  den=b-a*c[i-1];c[i]=cc/den;d[i]=(r-a*d[i-1])/den
 for i in range(n-2,0,-1):m[i]=d[i]-c[i]*m[i+1]
 i=next(i for i in range(n-1) if x<=pts[i+1][0]);x0,y0=pts[i];x1,y1=pts[i+1];h=x1-x0;a=(x1-x)/h;b=(x-x0)/h
 return a*y0+b*y1+((a**3-a)*m[i]+(b**3-b)*m[i+1])*h*h/6
for _ in range(1000):
 black=rng.randrange(255);white=rng.randrange(black+1,256);ob=rng.randrange(256);ow=rng.randrange(ob,256);g=rng.randrange(10,1000)
 a=black|(ob<<8)|(ow<<16);b=white*1000+g
 assert (a&255,(a>>8)&255,a>>16,b//1000,b%1000)==(black,ob,ow,white,g)
 u=whole((rng.randrange(256)-black)/(white-black));t=gamma_ratio(u,g/100);q=gamma_direct(u,g/100)
 assert math.isclose(t,q,abs_tol=1e-10);assert 0<=whole((ob+whole(t)*(ow-ob))/255)<=1
for _ in range(1000):
 x1,x2=sorted(rng.sample(range(1,255),2));y1,y2=rng.randrange(256),rng.randrange(256);pts=[(0,0),(x1/255,y1/255),(x2/255,y2/255),(1,1)]
 x=rng.randrange(256)/255;actual=curve_closed(x,pts);ref=spline_oracle(x,pts)
 assert math.isclose(actual,ref,abs_tol=1e-10)
 assert math.isclose(curve_closed(x1/255,pts),y1/255,abs_tol=1e-10)
 assert math.isclose(curve_closed(x2/255,pts),y2/255,abs_tol=1e-10)
 opacity=rng.random();alpha=rng.random();out=((1-opacity)*x+opacity*whole(actual))*alpha
 assert 0<=out<=alpha
print('[PASS] 1000 packed Levels / gamma toe and 1000 natural spline / opacity cases')
