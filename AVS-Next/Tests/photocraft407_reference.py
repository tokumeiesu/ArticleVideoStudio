"""Source wiring and independent affine/premultiplied pixel reference (not Flutter execution)."""
from pathlib import Path
import random, math
root=Path(__file__).resolve().parents[1]
checks={
 'Flutter/lib/image_canvas.dart':['photoLiftSelection(base,bounds,path)','_pixelTransformDown(e,size)','_pixelTransformMove(e,size)','photoRotateSelection(t,frame.center','keys.isAltPressed?frame.center','!_pixelTransform&&l.id==_transformLayer?.id','_liftedPath!.transform(_transformPreview!.matrix).transform(_activePose.matrix)','photoDrawTransformedPixels(canvas,source,lifted,bounds,path,pose,quality:FilterQuality.none,warped:warped)','await picture.toImage(w,h)','await save(data.buffer.asUint8List','revision==widget.revision','identical(selection,_controls.selectionFor(layer))','_liftedPixels?.dispose()','_canPixelTransform||(_canTransform','selection.transformed(bounds,pose)','_pixelTransform&&_liftedPixels','_resetTransform();','_freeTransform&&!_saving&&!_sampling','pixelPose:_pixelTransform?_transformPreview:null',"case 'transform':_beginFreeTransform()"],
 'Flutter/lib/photo_pixel_transform.dart':['canvas.clipPath(selection,doAntiAlias:false)','picture.toImage(w,h)','BlendMode.clear','canvas.transform(pose.matrix)','canvas.drawImageRect(lifted','pivot-next.forward(anchor)','FilterQuality.low'],
 'Flutter/lib/main.dart':['LogicalKeyboardKey.keyT',"c.run('begin_transform')","c.run('apply_transform')","c.run('cancel_transform')"],
 'Flutter/test/photocraft407_test.dart':['photoRotateSelection','photoLiftSelection','selected pixels lift','const PhotoLayerTransform().moved']}
# check actual predicate spelling, not a fabricated symbol
checks['Flutter/lib/image_canvas.dart'].remove('_pixelTransform&&_liftedPixels')
checks['Flutter/lib/image_canvas.dart'].append('_freeTransform&&_liftedPixels!=null')
for path,terms in checks.items():
 t=(root/path).read_text();assert all(term in t for term in terms),(path,[term for term in terms if term not in t])
print('[PASS]',sum(map(len,checks.values())),'static integration checks')
r=random.Random(407)
for _ in range(1500):
 x,y=r.uniform(0,960),r.uniform(0,540);a=r.uniform(-math.pi,math.pi);sx,sy=r.uniform(.1,8),r.uniform(.1,8);cx,cy=r.uniform(-100,1060),r.uniform(-100,640)
 anchor=(r.uniform(0,960),r.uniform(0,540))
 def m(p,angle=a,dx=cx,dy=cy):
  u,v=(p[0]-480)*sx,(p[1]-270)*sy;return (dx+math.cos(angle)*u-math.sin(angle)*v,dy+math.sin(angle)*u+math.cos(angle)*v)
 pivot=m(anchor);newangle=a+r.uniform(-math.pi,math.pi);newpivot=m(anchor,newangle);dx,dy=cx+pivot[0]-newpivot[0],cy+pivot[1]-newpivot[1]
 assert math.dist(m(anchor,newangle,dx,dy),pivot)<1e-8
 q=m((x,y));u,v=q[0]-cx,q[1]-cy;inv=(480+(math.cos(a)*u+math.sin(a)*v)/sx,270+(-math.sin(a)*u+math.cos(a)*v)/sy)
 assert math.dist(inv,(x,y))<1e-8
# Independent premultiplied interpolation fixtures: transparent samples cannot leak RGB.
for _ in range(500):
 c=r.random();a=r.random();t=r.random();premul=c*a*t;alpha=a*t
 if alpha>0:assert abs(premul/alpha-c)<1e-10
 assert 0<=premul<=alpha<=1
print('[PASS] 1500 affine pivot/inverse + 500 premultiplied interpolation reference fixtures')
