"""Static connection checks + independent model (not Flutter runtime)."""
from pathlib import Path
import math,random
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_gradient_handles420.dart':['photoGradientInsert425','row.length>=16','ramp.opacity(t):ramp.rgb(t).toDouble()','row.insert(at,[t,value])','photoGradientEdit425','row.length<=2','row.removeAt(i)','value!=value.truncateToDouble()','photoGradientTrack425','row*20*unit','_replaceGradient422(root,old,PhotoEffectRecipe.fromJson'],
 'Flutter/lib/image_canvas.dart':['_gradientHit425','_gradientIdentity425','identity==_gradientIdentity425()','_gradientMenu425=true','_gradientMenu425=false','_gradientEditMenu425(stop,e.position,direct:!longPress)','Duration(milliseconds:300)','Duration(milliseconds:500)','(e.position-press).distance<5','if(_gradientHandle420>=4)return','else if(!dragged)_gradientTap425','photoGradientInsert425(root,handle==4,t)','photoGradientEdit425(root,stop,remove:true)','showColorCircle(context,stop.color)','showDialog<double>','if(current()&&!identical(root,next))await _commitGradient420(next)','_gradientLastTapKey425=null','_gradientPress425=null','kSecondaryMouseButton','_gradientTrack427(screen,guide,tolerance/12,-1)','canvas.drawLine(a+shift,b+shift'],
 'Flutter/lib/photocraft_chrome.dart':['線または色・不透明度の列をクリックして追加'],
 'Flutter/test/photocraft425_test.dart':['insert samples RGB channels','reject stale markers','track projection matches']}
for f,terms in checks.items():
 for term in terms:assert term in (root/f).read_text(),(f,term)
print('PASS',sum(map(len,checks.values())),'static source connections')
r=random.Random(425)
def sample(row,t):
 i=next((i for i in range(len(row)-1) if t<=row[i+1][0]),len(row)-2);a,b=row[i:i+2];f=max(0,min(1,(t-a[0])/(b[0]-a[0])))
 return tuple(x+(y-x)*f for x,y in zip(a[1],b[1]))
for _ in range(1000):
 n=r.randint(2,15);xs=[0]+sorted(r.sample(range(1,9999),n-2))+[10000];xs=[x/10000 for x in xs]
 row=[(x,tuple(r.randint(0,255) for _ in range(3))) for x in xs];alpha=[(x,(r.random(),)) for x in xs]
 i=r.randrange(n-1);t=(xs[i]+xs[i+1])/2;rev=bool(r.getrandbits(1));display=1-t if rev else t
 actual=1-display if rev else display;assert abs(actual-t)<1e-12
 for original,quantized in [(row,True),(alpha,False)]:
  color=sample(original,actual);v=tuple(math.floor(c+.5) for c in color) if quantized else color
  inserted=original[:i+1]+[(actual,v)]+original[i+1:]
  assert len(inserted)<=16 and all(a[0]<b[0] for a,b in zip(inserted,inserted[1:]))
  for f in [0,.2,.5,.8,1]:
   p=xs[i]+(xs[i+1]-xs[i])*f
   assert max(abs(a-b) for a,b in zip(sample(original,p),sample(inserted,p)))<=(.5000001 if quantized else 1e-12)
  assert inserted[:i+1]+inserted[i+2:]==original
print('PASS 2000 independent insertion / sampling / removal cases')
for _ in range(1000):
 a=(r.uniform(-500,500),r.uniform(-500,500));angle=r.uniform(0,2*math.pi);length=r.uniform(30,900);u=(math.cos(angle),math.sin(angle));d=tuple(x*length for x in u);n=(-u[1],u[0]);unit=r.uniform(.1,4);t=r.random()
 for row in [-1,0,1]:
  p=tuple(x+y*t+z*row*20*unit for x,y,z in zip(a,d,n));q=tuple(x-y-z*row*20*unit for x,y,z in zip(p,a,n));proj=sum(x*y for x,y in zip(q,d))/length**2
  assert abs(proj-t)<1e-12
print('PASS 3000 independent track projection cases')
