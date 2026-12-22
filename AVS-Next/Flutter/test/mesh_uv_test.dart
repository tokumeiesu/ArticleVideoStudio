import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_uv.dart';
import 'package:avs_next/mesh_obj.dart';

void main(){
  test('cube unwrap has six separate packed islands; weld only same position and UV',(){
    final d=MeshDocument.initial(),uv=MeshUv.unwrap(d.vertices,d.faces),islands=MeshUv.islands(d.faces,uv);
    expect(islands.length,6);expect(islands.every((g)=>g.length==6),isTrue);
    expect(uv.every((p)=>p.dx>0&&p.dx<1&&p.dy>0&&p.dy<1),isTrue);
    expect(MeshUv.welded(d.faces,uv,0),[0,3]);
    final moved=MeshUv.transform(uv,islands.first.toSet(),offset:const Offset(.1,.2),degrees:90,scale:1.2);
    for(var i=0;i<uv.length;i++){if(!islands.first.contains(i))expect(moved[i],uv[i]);}
    final packed=MeshUv.pack(d.faces,moved);expect(MeshUv.islands(d.faces,packed).length,6);expect(packed.every((p)=>p.dx>0&&p.dx<1&&p.dy>0&&p.dy<1),isTrue);
  });
  test('UV save, palette, smooth angle and topology edits preserve corner associations',(){
    final base=MeshDocument.initial().addMaterial().assignMaterial({0},1).withSmoothAngle(30);
    final d=base.withUv(MeshUv.unwrap(base.vertices,base.faces));final uv=d.uv!;
    expect(MeshDocument.parse(jsonDecode(jsonEncode(d.toJson()))).uv,uv);
    expect(d.withRender(const MeshRenderSettings()).uv,uv);expect(d.translate({0},0,.1).uv,uv);
    expect(d.edit(rotation:[0,0,0]).uv,uv);expect(d.withSmoothAngle(180).uv,uv);
    final split=d.subdivideFaces({0}),m=(uv[0]+uv[1]+uv[2])/3.0;
    expect(split.uv!.take(3),[uv[0],uv[1],m]);expect(split.uv!.skip(uv.length),[uv[1],uv[2],m,uv[2],uv[0],m]);expect(split.slotAt(split.faces.length-1),1);
    final flipped=d.flipNormals({0});expect(flipped.uv!.take(3),[uv[0],uv[2],uv[1]]);expect(flipped.slotAt(0),1);
    final dup=d.duplicateParts({0},0,.5);expect(dup.uv,[...uv,...uv]);expect(dup.deleteParts({0}).uv,uv);
    expect(()=>d.extrude(0,.1),throwsFormatException);expect(()=>d.appendPrimitive('cube'),throwsFormatException);
    expect(d.withUv(null).uv,isNull);expect(d.edit(primitive:'sphere').uv,isNull);
  });
  test('strict optional UV field; old document unchanged',(){
    final d=MeshDocument.initial();expect(d.toJson().containsKey('uv'),isFalse);
    for(final bad in [null,[],List.generate(36,(_)=>[101,0]),List.generate(36,(_)=>[0,double.nan]),List.generate(36,(_)=>[0,0,0])]){expect(()=>MeshDocument.parse({...d.toJson(),'uv':bad}),throwsFormatException);}
    expect(()=>MeshUv.transform([Offset.zero],{0},offset:const Offset(101,0)),throwsFormatException);
  });
  test('OBJ UV indices and seams roundtrip with shared position vertices',(){
    const obj='v 0 0 0\nv 1 0 0\nv 1 1 0\nv 0 1 0\nvt 0 0\nvt 1 0\nvt 1 1\nvt .2 .2\nvt .5 1\nvt 0 1\nf 1/1 2/2 3/3\nf 1/-3 3/-2 4/-1\n';
    final d=MeshObj.decode(utf8.encode(obj));expect(d.vertices.length,4);expect(d.uv!.length,6);expect(MeshUv.islands(d.faces,d.uv!).length,2);
    final again=MeshObj.decode(utf8.encode(MeshObj.encode(d)));expect(again.faces,d.faces);expect(again.uv,d.uv);
    expect(()=>MeshObj.decode(utf8.encode(obj.replaceFirst('1/1','1'))),throwsFormatException);
  });
}
