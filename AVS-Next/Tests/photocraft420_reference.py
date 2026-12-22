"""Static source connections + independent line geometry; not Flutter execution."""
from pathlib import Path
import math, random
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/photocraft_gradient_handles420.dart':["r.mode=='gradientFill'","r.gradientShape=='linear'",'center-half,center+half',"'gradientScale':(d.distance/chord)","'gradientX':", "'gradientY':",'identical(stage,old)?updated:stage'],
 'Flutter/lib/image_canvas.dart':['if(!_effectRunning420)unawaited(_drainEffect420())','while(mounted&&_effectPending420!=null)','generation!=_effectGeneration420','revision!=widget.revision','epoch!=_controls.projectEpoch','_effectPending420=null','_effectGeneration420++','image?.dispose()',"'avs-canvas-draft:${widget.layerId}'",'l.id==widget.layerId)CanvasLayer(l.id,_effectKey420','photoMaskWithDabs(widget.effectRecipe420,_maskDabs)','_gradientMove420(e,size)','_gradientHandle420==1?Offset.zero:delta','_gradientHandle420==0?Offset.zero:delta','_commitGradient420(draft)','gradientGuide420:_gradientGuide420','if(gradientGuide420.length==2)','_clearEffect420();_gradientLineStart420=null'],
 'Flutter/lib/raster_docks.dart':['previewSide:side','renderEffect420(recipe,side:640)','effectCurrent420()','await b.saveEffect!(png,id!,canvasFolderId,canvasRevision,sourcePath!,recipe.toJson())',"b.controls.tool('gradient')"],
 'Flutter/lib/photocraft_chrome.dart':['グラデーション（ライブ）','!liveGradient420',"c.can('cancel_mask')"],
 'Flutter/lib/main.dart':["rasterControls.requestPhotoFilter('gradientFill');rasterControls.tool('gradient')"],
 'Flutter/test/photocraft420_test.dart':['linear handles round trip','normal image mask preview recipe','expect(source,original)']
}
for f,terms in checks.items():
 for t in terms:assert t in (root/f).read_text(),(f,t)
print('PASS',sum(map(len,checks.values())),'static source connections')
r=random.Random(420)
for _ in range(2000):
 w,h=r.uniform(50,960),r.uniform(50,540);a=r.uniform(0,2*math.pi);s=r.uniform(.01,10);x,y=r.uniform(-.8,.8),r.uniform(-.8,.8)
 ux,uy=math.cos(a),-math.sin(a);ch=min(w/max(abs(ux),1e-6),h/max(abs(uy),1e-6));cx,cy=w*(.5+x),h*(.5+y)
 p=(cx-ux*ch*s/2,cy-uy*ch*s/2);q=(cx+ux*ch*s/2,cy+uy*ch*s/2)
 dx,dy=q[0]-p[0],q[1]-p[1];length=math.hypot(dx,dy);aa=-math.atan2(dy,dx)%(2*math.pi)
 assert abs(math.sin(aa-a))<1e-10
 assert abs(length/min(w/max(abs(dx/length),1e-6),h/max(abs(dy/length),1e-6))-s)<1e-10
 assert abs((p[0]+q[0])/2/w-.5-x)<1e-10 and abs((p[1]+q[1])/2/h-.5-y)<1e-10
 shift=(.1*w,-.1*h);p2=(p[0]+shift[0],p[1]+shift[1]);q2=(q[0]+shift[0],q[1]+shift[1]);assert abs(math.dist(p2,q2)-length)<1e-9
print('PASS 2000 independent gradient endpoint and line translation cases')
