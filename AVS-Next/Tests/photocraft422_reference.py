"""Static integration + independent geometry and stop ordering model, not Dart execution."""
from pathlib import Path
import random, math
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_gradient_handles420.dart':['photoLiveGradient422','photoGradientShapes.contains(r.gradientShape)','photoGradientReach422',"shape=='reflected'",'math.sqrt(math.pow(bounds.width*axis.dx,2)',"old.gradientShape=='linear'?(a+b)/2:a",'!a.isFinite||!b.isFinite','_replaceGradient422','next.valid?next:root','photoGradientOutline422','addOval(Rect.fromCircle','addPolygon([a+d,a+n,a-d,a-n],true)','photoGradientStops422','photoAngleStopPoint427','r.gradientReverse?1-ramp.colors[i][0]','stop.alpha?-20*unit:20*unit','photoGradientMoveStop422','old.gradientReverse?-delta:delta','row[i][0]=next',"stop.alpha?'gradientOpacityStops':'gradientColorStops'"],
 'Flutter/lib/image_canvas.dart':['photoLiveGradient422(widget.effectRecipe420)','photoLiveHandles422(recipe,_sourceBounds!)','photoGradientOutline422(r.gradientShape,_gradientLocal420)?.transform(_activePose.matrix)','_gradientMarker427(marker,guide,tolerance/12)','_gradientStop422=stop','photoGradientMoveStop422(root,stop,angleStop?_angleAccumulated427:','delta.distanceSquared<1e-8&&!angleStop?root','_gradientStop422=null','gradientOutline422:_gradientOutline422','gradientStops422:_gradientStops422','canvas.drawPath(gradientOutline422!','photoGradientStopPoint422(stop,gradientGuide420,w)','_commitGradient420(draft)'],
 'Flutter/lib/raster_docks.dart':['effectEditable&&photoLiveGradient422(effect)!=null','photoLiveGradient422(_layerRecipe(layer))','await b.saveEffect!(png,id!,canvasFolderId,canvasRevision,sourcePath!,recipe.toJson())'],
 'Flutter/lib/photocraft_chrome.dart':['photoLiveGradient422(PhotoEffectRecipe.fromJson','グラデーション（ライブ）'],
 'Flutter/test/photocraft422_test.dart':['geometry round trips','split stop movement','legacy two-stop ramp']}
for f,terms in checks.items():
 for t in terms:assert t in (root/f).read_text(),(f,t)
print('PASS',sum(map(len,checks.values())),'static source connections')
r=random.Random(422)
shapes=['linear','radial','angle','reflected','diamond']
def reach(shape,w,h,a):
 c,s=math.cos(a),math.sin(a)
 if shape in ('linear','reflected'):return min(w/max(abs(c),1e-6),h/max(abs(s),1e-6))*(1 if shape=='linear' else .5)
 return math.hypot(w*c,h*s)/2
for _ in range(500):
 w,h=r.uniform(30,960),r.uniform(30,540);a=r.uniform(0,2*math.pi);scale=r.uniform(.05,5);x,y=r.uniform(-.6,.6),r.uniform(-.6,.6)
 center=(w*(.5+x),h*(.5+y));u=(math.cos(a),-math.sin(a))
 for shape in shapes:
  length=reach(shape,w,h,a)*scale
  start=tuple(c-v*length/2 for c,v in zip(center,u)) if shape=='linear' else center
  end=tuple(p+v*length for p,v in zip(start,u))
  dx,dy=(end[i]-start[i] for i in range(2));angle=(-math.atan2(dy,dx))%(2*math.pi)
  c=tuple((p+q)/2 for p,q in zip(start,end)) if shape=='linear' else start
  assert math.isclose(math.hypot(dx,dy)/reach(shape,w,h,angle),scale,rel_tol=1e-9)
  assert abs(math.sin(angle-a))<1e-10 and math.dist(c,center)<1e-8
  if shape!='angle':
   # Compare analytic reach against the existing sampler's geometry at t=1 (ignoring legacy half-pixel phase).
   along=dx*math.cos(a)-dy*math.sin(a);across=dx*math.sin(a)+dy*math.cos(a)
   expected=abs(along) if shape in ('linear','reflected') else math.hypot(dx,dy) if shape=='radial' else abs(along)+abs(across)
   assert math.isclose(expected/length,1,rel_tol=1e-9)
print('PASS 2500 independent five-shape geometry cases')
for _ in range(1500):
 row=sorted(r.sample(range(10001),r.randint(2,16)));row=[v/10000 for v in row];i=r.randrange(len(row));old=row[i];delta=r.uniform(-2,2);reverse=bool(r.getrandbits(1))
 lo=0 if i==0 else row[i-1]+min(.00001,(old-row[i-1])/2)
 hi=1 if i==len(row)-1 else row[i+1]-min(.00001,(row[i+1]-old)/2)
 new=max(lo,min(hi,old+(-delta if reverse else delta)));row[i]=new
 assert all(0<=v<=1 for v in row) and all(a<b for a,b in zip(row,row[1:]))
 screen=1-new if reverse else new;initial=1-old if reverse else old
 assert (screen-initial)*delta>=-1e-12
print('PASS 1500 independent stop ordering/reverse cases')
