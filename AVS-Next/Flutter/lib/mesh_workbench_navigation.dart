part of 'mesh_editor.dart';

/// View-only operations; never alter the source document or placement identity.
List<double> meshSelectionCenter(MeshDocument doc,Set<int> ids,{bool bounds=false})=>List<double>.generate(3,(i){
 final values=ids.map((id)=>doc.vertices[id][i]);
 return bounds?(values.reduce(math.min)+values.reduce(math.max))/2:values.fold<double>(0,(a,b)=>a+b)/ids.length;
});
MeshView meshFrameView(MeshDocument doc,MeshView view,Size size,{Set<int> ids=const {}}){
 if(size.isEmpty||doc.vertices.isEmpty)return view;
 final points=(ids.isEmpty?doc.vertices:ids.map((i)=>doc.vertices[i])).map((p)=>view.transform(doc.transform(p))).toList();
 final xs=points.map((p)=>p[0]),ys=points.map((p)=>p[1]);
 final x0=xs.reduce(math.min),x1=xs.reduce(math.max),y0=ys.reduce(math.min),y1=ys.reduce(math.max);
 final unit=92*math.min(size.width/960,size.height/540);
 final zoom=math.min(size.width/(unit*math.max(.1,x1-x0)),size.height/(unit*math.max(.1,y1-y0)))*.7;
 final z=zoom.clamp(.5,5.0).toDouble();
 return view.edit(zoom:z,pan:Offset(-(x0+x1)/2,(y0+y1)/2)*(unit*z));
}

/// A projected local-axis rotation circle. Inverse projection supplies the true
/// plane angle, rather than mapping horizontal pointer travel to degrees.
class MeshRotationRing {
 const MeshRotationRing(this.origin,this.u,this.v);
 final Offset origin,u,v;
 Offset at(double t)=>origin+u*math.cos(t)+v*math.sin(t);
 double get determinant=>u.dx*v.dy-u.dy*v.dx;
 bool get draggable=>determinant.abs()>150;
 double? angle(Offset point){
  if(!draggable)return null;
  final q=point-origin,a=(q.dx*v.dy-q.dy*v.dx)/determinant,b=(u.dx*q.dy-u.dy*q.dx)/determinant;
  if(a*a+b*b<.0025)return null;
  return math.atan2(b,a);
 }
 double distance(Offset point){
  var best=double.infinity;var previous=at(0);
  for(var i=1;i<=72;i++){final next=at(i*2*math.pi/72),d=next-previous,r=point-previous;
   final t=d.distanceSquared<1e-12?0.0:((r.dx*d.dx+r.dy*d.dy)/d.distanceSquared).clamp(0.0,1.0).toDouble();
   best=math.min(best,(point-(previous+d*t)).distance);previous=next;
  }return best;
 }
}
List<MeshRotationRing> meshRotationRings(MeshDocument doc,MeshView view,Size size,Offset origin){
 final unit=92*math.min(size.width/960,size.height/540)*view.zoom;
 final axes=List<Offset>.generate(3,(i){final p=doc.transform(List<double>.generate(3,(j)=>i==j?1.0:0.0)),length=math.sqrt(MeshDocument.dot(p,p));return length<1e-10||unit<=0?Offset.zero:view.localAxis(doc,i,size)*(65/(unit*length));});
 return List.generate(3,(i)=>MeshRotationRing(origin,axes[(i+1)%3],axes[(i+2)%3]));
}
int? meshRingHit(List<MeshRotationRing> rings,Offset point){
 int? hit;var best=9.0;
 for(var i=0;i<rings.length;i++){if(!rings[i].draggable)continue;final d=rings[i].distance(point);if(d<best){best=d;hit=i;}}
 return hit;
}
double meshWrappedAngle(double delta)=>math.atan2(math.sin(delta),math.cos(delta));
class MeshRotationRingPainter extends CustomPainter{
 const MeshRotationRingPainter(this.rings,{this.active});final List<MeshRotationRing> rings;final int? active;
 @override bool hitTest(Offset position)=>meshRingHit(rings,position)!=null;
 @override void paint(Canvas canvas,Size size){
  const colors=[Color(0xffeb5757),Color(0xff6bbd43),Color(0xff4b95ef)];
  for(var i=0;i<rings.length;i++){final r=rings[i],p=Path();for(var j=0;j<=72;j++){final q=r.at(j*2*math.pi/72);if(j==0){p.moveTo(q.dx,q.dy);}else{p.lineTo(q.dx,q.dy);}}p.close();canvas.drawPath(p,Paint()..color=colors[i].withAlpha(!r.draggable?90:active!=null&&active!=i?110:255)..style=PaintingStyle.stroke..strokeWidth=active==i?3:2);}
 }
 @override bool shouldRepaint(covariant MeshRotationRingPainter old)=>true;
}
