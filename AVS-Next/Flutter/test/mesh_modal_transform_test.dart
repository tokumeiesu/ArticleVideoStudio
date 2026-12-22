import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  const size=Size(960,540), view=MeshView(pitch:25,yaw:35,zoom:1.3);
  test('view-plane movement projects exactly; preview never compounds',(){
    final base=MeshDocument.initial(), ids={0};
    const delta=Offset(10,-7);
    final first=meshModalTransform(base,ids,'move',null,delta,view,size);
    final second=meshModalTransform(base,ids,'move',null,delta,view,size);
    expect(first.vertices,second.vertices);
    final origin=view.project(view.transform(base.transform(base.vertices[0])),size);
    final moved=view.project(view.transform(first.transform(first.vertices[0])),size);
    expect(moved.dx-origin.dx,closeTo(delta.dx,1e-7));expect(moved.dy-origin.dy,closeTo(delta.dy,1e-7));
    expect(first.vertices[1],base.vertices[1]);
    expect(meshModalTransform(base,ids,'move',null,Offset.zero,view,size),same(base));
  });
  test('numeric axes, snap, topology and UV stay intact',(){
    final seed=MeshDocument.initial(),base=seed.withUv(seed.defaultUv()),ids={0};
    final moved=meshModalTransform(base,ids,'move',2,Offset.zero,view,size,numeric:'.25');
    expect(moved.vertices[0][2],closeTo(base.vertices[0][2]+.25,1e-8));
    expect(moved.faces,base.faces);expect(moved.uv,base.uv);expect(moved.rgb,base.rgb);
    final snapped=meshModalTransform(base,ids,'move',0,view.localAxis(base,0,size)*.14,view,size,snap:true);
    expect(snapped.vertices[0][0],closeTo(base.vertices[0][0]+.1,1e-8));
    expect(()=>meshModalTransform(base,ids,'move',0,Offset.zero,view,size,numeric:'-'),throwsFormatException);
    expect(()=>meshModalTransform(base,ids,'scale',0,Offset.zero,view,size,numeric:'0'),throwsFormatException);
  });
  test('proportional edit follows smooth/linear/sharp falloff, no outside change',(){
    final base=MeshDocument.initial(),ids={0};
    final distance=(base.vertices[0][0]-base.vertices[1][0]).abs();
    expect(distance,greaterThan(0));
    final w=meshInfluenceWeights(base,ids,distance*2,0);
    final moved=meshModalTransform(base,ids,'move',2,Offset.zero,view,size,numeric:'.2',influence:w);
    expect(w[0],1);expect(w[1],closeTo(.5,1e-8));
    expect(moved.vertices[1][2],closeTo(base.vertices[1][2]+.1,1e-8));
    final narrow=meshInfluenceWeights(base,ids,.01,2);
    expect(narrow.skip(1),everyElement(0.0));
  });
  test('box selection supports projected vertices, edges and faces',(){
    final base=MeshDocument.initial();
    final p=view.project(view.transform(base.transform(base.vertices[0])),size);
    expect(meshBoxSelection(base,MeshMode.vertex,Rect.fromCenter(center:p,width:.001,height:.001),size,view:view),contains(0));
    final rect=Rect.fromLTWH(-10000,-10000,20000,20000);
    expect(meshBoxSelection(base,MeshMode.edge,rect,size,view:view).length,base.edges.length);
    expect(meshBoxSelection(base,MeshMode.face,rect,size,view:view).length,base.faces.length);
    expect(meshBoxSelection(base,MeshMode.object,rect,size,view:view),isEmpty);
  });
}
