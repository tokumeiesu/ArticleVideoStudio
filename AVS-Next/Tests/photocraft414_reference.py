"""Static wiring and independent RGB8 numerical oracles; not shader execution."""
from pathlib import Path
import random, math
from fractions import Fraction
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/photo_adjustment.rs':['"photo_filter" if','"selective_color" if','with_selective','/selective','self.mode==18{17}','self.mode==19{18}','table[0][i+9]','selective_and_filter_canonical_history414'],
 'Core/avs_core/src/lib.rs':['CreatePhotoSelectiveAdjustment','EditPhotoSelectiveAdjustment','with_selective(rows)','expected_revision==self.revision'],
 'Core/avs_core/src/gpu.rs':['recipe.curve_lut()','curve_buffer.or(channel_buffer)','filter_selective_pixels414'],
 'Core/avs_core/src/gpu_composite.wgsl':['case 17u','case 18u','filter414','selective414','src[256u+i]','src[512u+i]','src[i+9u]','0.96422,1.0,0.82521','adjustment_mask404'],
 'Tools/photo_tone402_source.frag':['filter414','selective414','uMode>17.5','uMode>16.5','0.96422,1.0,0.82521','uCurve411','uMaskDensity'],
 'Flutter/lib/photocraft_document_adjustment.dart':['create_photo_selective_adjustment','edit_photo_selective_adjustment','_SelectiveDialog414','selectiveImage414','showColorCircle','相対値','絶対値','選択色域を初期化','輝度を保持'],
 'Flutter/lib/image_canvas.dart':['selectiveImage414(recipe.selective!)','shader.setImageSampler(2,curveImage??lower)'],
 'Flutter/test/photo_filter_selective414_test.dart':['filter and selective canonical recipes','canvas filter and selective pixels'],
}
for f,terms in checks.items():
 s=(ROOT/f).read_text()
 for t in terms:assert t in s,(f,t)
print('[PASS]',sum(map(len,checks.values())),'static connections')
# Separate matrix multiplication and per-pixel sequential calculation.
A=[[.436074,.385064,.143080],[.222504,.716878,.060618],[.013932,.097104,.714173]]
B=[[3.133856,-1.616867,-.490615],[-.978768,1.916142,.033454],[.071945,-.228991,1.405243]]
D=[.96422,1,.82521]
dot=lambda x,y:sum(a*b for a,b in zip(x,y))
mat=lambda a,x:[dot(r,x) for r in a]
decode=lambda x:x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4
encode=lambda x:x*12.92 if x<=.0031308 else 1.055*x**(1/2.4)-.055
clamp=lambda x:max(0,min(1,x))
lum=lambda x:dot(x,[.3,.59,.11])
def preserve(c,l):
 c=[x+l-lum(c) for x in c];lo,hi=min(c),max(c)
 if lo<0:c=[l+(x-l)*l/max(l-lo,1e-7) for x in c]
 if hi>1:c=[l+(x-l)*(1-l)/max(hi-l,1e-7) for x in c]
 return c
rng=random.Random(414)
for _ in range(1000):
 c=[rng.randrange(256)/255 for _ in range(3)];f=[rng.randrange(256)/255 for _ in range(3)];d=rng.randrange(101)/100
 t=[1-d+d*v/w for v,w in zip(mat(A,list(map(decode,f))),D)]
 x=list(map(decode,c));seq=mat(B,[a*b for a,b in zip(mat(A,x),t)])
 m=[[sum(B[i][k]*t[k]*A[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
 direct=mat(m,x);assert max(abs(v-w) for v,w in zip(seq,direct))<1e-12
 if d==0:assert max(abs(v-w) for v,w in zip(seq,x))<5e-6
 corrected=[clamp(v) for v in preserve(list(map(encode,seq)),lum(c))]
 assert all(0<=v<=1 for v in corrected);assert abs(lum(corrected)-lum(c))<1e-7
print('[PASS] 1000 photo filters: folded matrix oracle, identity, encoded luminosity')
# Nine range weights, independently derive chroma memberships from sorted channels.
def weights(c):
 hi,lo=max(c),min(c);mid=sum(c)-hi-lo
 return [hi-mid if c[0]>=hi else 0,mid-lo if c[2]<=lo else 0,hi-mid if c[1]>=hi else 0,mid-lo if c[0]<=lo else 0,hi-mid if c[2]>=hi else 0,mid-lo if c[1]<=lo else 0,max(0,2*(lo-.5)),clamp(1-abs(hi-.5)-abs(lo-.5)),max(0,2*(.5-hi))]
def calc(c,rows,rel):
 w=weights(c);out=[]
 for i,v in enumerate(c):
  ink=1-v;delta=0
  for j,row in enumerate(rows):
   d=(row[i]+row[3])/100;factor=ink if rel else min(1,2*v) if d>0 else min(1,2*ink);delta+=d*factor*w[j]
  out.append(clamp(v-delta))
 return out
for _ in range(1000):
 rgb=[rng.randrange(256) for _ in range(3)];c=[v/255 for v in rgb];rows=[[rng.randint(-100,100) for _ in range(4)] for _ in range(9)];rel=bool(rng.randrange(2))
 # Exact integer membership in six hue sectors (ties share the same zero or nonzero weights).
 r,g,b=rgb;lo,mid,hi=sorted(rgb);w=[max(0,r-max(g,b)),max(0,min(r,g)-b),max(0,g-max(r,b)),max(0,min(g,b)-r),max(0,b-max(r,g)),max(0,min(r,b)-g),max(0,2*lo-255),max(0,255-abs(2*hi-255)/2-abs(2*lo-255)/2),max(0,255-2*hi)]
 w=[Fraction(v,255) if isinstance(v,int) else Fraction(v)/255 for v in w];want=[]
 for i,v in enumerate(rgb):
  x=Fraction(v,255);ink=1-x;delta=0
  for k,row in enumerate(rows):
   d=Fraction(row[i]+row[3],100);factor=ink if rel else min(1,2*x) if d>0 else min(1,2*ink);delta+=d*factor*w[k]
  want.append(float(clamp(x-delta)))
 assert max(abs(x-y) for x,y in zip(calc(c,rows,rel),want))<1e-12
 assert calc(c,[[0]*4 for _ in range(9)],rel)==c
 table=[[0]*256 for _ in range(3)]
 for j,row in enumerate(rows):
  for i in range(3):table[i][j]=row[i]+100
  table[0][j+9]=row[3]+100
 assert [[table[i][j]-100 for i in range(3)]+[table[0][j+9]-100] for j in range(9)]==rows
assert calc([1,0,0],[[50,0,0,0]]+[[0]*4]*8,False)==[.5,0,0]
assert calc([1,0,0],[[50,0,0,0]]+[[0]*4]*8,True)==[1,0,0]
print('[PASS] 1000 selective colors: rational oracle, identity and parameter table roundtrip')
