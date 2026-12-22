"""Static integration checks and independent spline oracle. Not Rust/Dart/GPU execution."""
from pathlib import Path
import random, math, numpy as np
ROOT=Path(__file__).resolve().parents[1]
checks={
'Core/avs_core/src/photo_adjustment.rs':['points:Option<[[i32;16];4]>','fn valid_points411','fn curve_table411','fn with_points','curve_lut','out.push_str("/points")','previous.points.is_none()||recipe.points.is_some()','arbitrary_curve_points_mask_history411'],
'Core/avs_core/src/lib.rs':['CreatePhotoCurvePoints','EditPhotoCurvePoints','with_points(points)?','expected_revision==self.revision'],
'Core/avs_core/src/gpu.rs':['recipe.curve_lut()','curve LUT 411','curve_buffer.or(channel_buffer)'],
'Core/avs_core/src/gpu_composite.wgsl':['case 13u','src[256u+','src[512u+','adjustment_mask404'],
'Flutter/lib/photocraft_document_adjustment.dart':['validCurvePoints411','curveTable411','composedCurveTables411','curveImage411','create_photo_curve_points','edit_photo_curve_points','_CurvePointsDialog411','graphFocus.requestFocus()','LogicalKeyboardKey.delete','LogicalKeyboardKey.tab,control:true','onPanDown','onPanUpdate','制御点を削除','points:points'],
'Flutter/lib/image_canvas.dart':['curveImage411(recipe.points!)','shader.setImageSampler(2,curveImage??lower)','curveImage?.dispose()'],
'Tools/photo_tone402_source.frag':['uniform sampler2D uCurve411','texture(uCurve411,vec2(x.r,0.5))','texture(uCurve411,vec2(x.g,0.5))','texture(uCurve411,vec2(x.b,0.5))'],
'Flutter/test/photo_curve_points411_test.dart':['arbitrary RGB curves','canvas arbitrary curve lookup']}
for path,terms in checks.items():
 s=(ROOT/path).read_text()
 for term in terms: assert term in s,(path,term)
print('[PASS]',sum(map(len,checks.values())),'static connections')
def sample(p,derivatives,k):
 i=next(i for i in range(len(p)-1) if k<=p[i+1][0]);x,y=p[i];xx,yy=p[i+1];h=xx-x;t=(k-x)/h;s=1-t
 return s*y+t*yy+((s**3-s)*derivatives[i]+(t**3-t)*derivatives[i+1])*h*h/6
def thomas(p):
 n=len(p);c=[0.]*n;d=[0.]*n;m=[0.]*n
 for i in range(1,n-1):
  h0=p[i][0]-p[i-1][0];h1=p[i+1][0]-p[i][0];den=2*(h0+h1)-h0*c[i-1];c[i]=h1/den;d[i]=(6*((p[i+1][1]-p[i][1])/h1-(p[i][1]-p[i-1][1])/h0)-h0*d[i-1])/den
 for i in range(n-2,0,-1):m[i]=d[i]-c[i]*m[i+1]
 return m
def dense(p):
 n=len(p);a=np.zeros((n,n));b=np.zeros(n);a[0,0]=a[-1,-1]=1
 for i in range(1,n-1):
  h=p[i][0]-p[i-1][0];hh=p[i+1][0]-p[i][0];a[i,i-1:i+2]=[h,2*(h+hh),hh];b[i]=6*((p[i+1][1]-p[i][1])/hh-(p[i][1]-p[i-1][1])/h)
 return np.linalg.solve(a,b)
q=lambda v:math.floor(max(0,min(255,v))+.5)
rng=random.Random(411)
for _ in range(1000):
 p=[(x,rng.randrange(256)) for x in [0]+sorted(rng.sample(range(1,255),rng.randrange(15)))+[255]];m=thomas(p);d=dense(p)
 for k in [rng.randrange(256),0,255]+[x for x,y in p]:
  assert abs(sample(p,m,k)-sample(p,d,k))<1e-7
  assert abs(q(sample(p,m,k))-q(sample(p,d,k)))<=1
 for x,y in p: assert q(sample(p,m,x))==y
identity=[(0,0),(255,255)];reverse=[(0,255),(255,0)]
assert [q(sample(identity,thomas(identity),x)) for x in range(256)]==list(range(256))
assert [q(sample(reverse,thomas(reverse),x)) for x in range(256)]==list(range(255,-1,-1))
print('[PASS] 1000 variable-point natural cubic curves, endpoints and identity/reverse fixtures')
