import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_texture.dart';

void main(){
  const size=Size(960,540),view=MeshView();
  final white=MeshTexture.parse({'width':64,'height':64,'rgb_hex':List.filled(4096,'ffffff').join()});
  MeshDocument quad()=>MeshDocument.initial().edit(rotation:[0,0,0],scale:[1,1,1]).geometry([[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0]],[[0,1,2],[0,2,3]]).withUv([Offset.zero,const Offset(1,0),const Offset(1,1),Offset.zero,const Offset(1,1),const Offset(0,1)]).withTexture(white);
  test('screen brush crosses shared triangle edge, keeps immutable source and roundtrips',(){
    final d=quad(),brush=MeshSurfacePaint(d,0,view,size);
    final p=brush.pick(size.center(Offset.zero))!;expect(p.$2.dx,closeTo(.5,1e-9));expect(p.$2.dy,closeTo(.5,1e-9));
    final out=brush.stroke(white,[(size.center(Offset.zero),1.0)],diameter:40,color:Colors.black,hardness:1);
    expect(out.sample(const Offset(.45,.55)),[0,0,0]);expect(out.sample(const Offset(.55,.45)),[0,0,0]);expect(out.sample(const Offset(.1,.1)),[255,255,255]);
    expect(white.sample(const Offset(.5,.5)),[255,255,255]);expect(MeshDocument.parse(d.withTexture(out).toJson()).texture!.same(out),isTrue);
    final half=brush.stroke(white,[(size.center(Offset.zero),.5)],diameter:40,color:Colors.black,hardness:1);expect(half.sample(const Offset(.5,.5)),[127,127,127]);
    expect(brush.stroke(white,[(size.center(Offset.zero),0.0)],diameter:40,color:Colors.black).same(white),isTrue);
  });
  test('front material occludes rear target; orbit changes visible surface',(){
    final d=quad().geometry([[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0],[-1,-1,1],[1,-1,1],[1,1,1],[-1,1,1]],[[0,1,2],[0,2,3],[4,5,6],[4,6,7]],uvMapping:[...quad().uv!,...quad().uv!]).addMaterial().assignMaterial({2,3},1);
    final center=size.center(Offset.zero),front=MeshSurfacePaint(d,0,view,size);expect(front.pick(center),isNull);expect(front.stroke(white,[(center,1.0)],diameter:40,color:Colors.black).same(white),isTrue);
    final rear=MeshSurfacePaint(d,0,const MeshView(yaw:180),size);expect(rear.pick(center),isNotNull);expect(rear.stroke(white,[(center,1.0)],diameter:40,color:Colors.black).same(white),isFalse);
  });
  test('separate UV charts receive distinct projected dabs, not an interpolated UV bridge',(){
    final d=quad().withUv([Offset.zero,const Offset(.3,0),const Offset(.3,.3),const Offset(.7,.7),const Offset(1,1),const Offset(.7,1)]);
    final brush=MeshSurfacePaint(d,0,view,size),out=brush.stroke(white,[(size.center(Offset.zero),1.0)],diameter:40,color:Colors.black,hardness:1);
    expect(out.sample(const Offset(.165,.145)),[0,0,0]);expect(out.sample(const Offset(.845,.865)),[0,0,0]);expect(out.sample(const Offset(.5,.5)),[255,255,255]);
    expect(()=>brush.stroke(white,[(Offset.zero,1.0)],diameter:129,color:Colors.black),throwsFormatException);
  });
}
