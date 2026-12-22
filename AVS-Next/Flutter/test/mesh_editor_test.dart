import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/preview_geometry.dart';
import 'package:flutter/material.dart';
void main(){
 test('smooth angle roundtrip, connected corner fans and sharp boundaries',(){
   final d=MeshDocument.initial();final flat=d.cornerNormals;
   expect(d.withSmoothAngle(30).cornerNormals,flat);
   final smooth=d.withSmoothAngle(180);expect(smooth.cornerNormals,isNot(equals(flat)));
   for(final n in smooth.cornerNormals.expand((x)=>x)){expect(MeshDocument.dot(n,n),closeTo(1,1e-10));}
   expect(MeshDocument.parse(smooth.toJson()).smoothAngle,180);
   expect(smooth.translate({0},0,.1).smoothAngle,180);
   expect(smooth.withRender(const MeshRenderSettings()).smoothAngle,180);
   expect(()=>MeshDocument.parse({...d.toJson(),'smooth_angle':181}),throwsFormatException);
   expect(()=>MeshDocument.parse({...d.toJson(),'smooth_angle':null}),throwsFormatException);
   final cylinder=d.edit(primitive:'cylinder').withSmoothAngle(45);
   final cap=cylinder.cornerNormals[0];expect(cap[0][1],closeTo(1,1e-10));
   expect(cylinder.cornerNormals[1][0][1],closeTo(0,1e-10));
 });
 test('normal flip and closed-component recalculation preserve palette',(){
   final d=MeshDocument.initial().addMaterial().assignMaterial({0,4},1).withSmoothAngle(45);
   final all={for(var i=0;i<d.faces.length;i++)i};
   final flipped=d.flipNormals({0,4});expect(flipped.faces[0],[d.faces[0][0],d.faces[0][2],d.faces[0][1]]);
   expect(flipped.faceSlots,d.faceSlots);expect(flipped.smoothAngle,45);
   expect(flipped.recalculateNormals(all).faces,d.faces);
   final inside=flipped.recalculateNormals(all,inside:true);expect(inside.faces,d.flipNormals(all).faces);
   expect(inside.faceSlots,d.faceSlots);
   expect(()=>d.recalculateNormals({0}),throwsFormatException);
   final open=d.geometry(d.vertices,[d.faces[0]],assignments:[1]);expect(()=>open.recalculateNormals({0}),throwsFormatException);
 });
 test('material defaults, bounds, shading and geometry roundtrip',(){
   final old=const MeshRenderSettings(lightYaw:0,lightPitch:0,ambient:0);
   expect(old.toJson().containsKey('specular'),isFalse);
   expect(old.shade([0,0,1],1,[100,50,25]),[100,50,25]);
   final r=old.edit(specular:.5,roughness:.75,emission:.2);
   expect(r.shade([0,0,1],1,[100,50,25]),[248,188,158]);
   expect(r.shade([0,0,-1],1,[100,50,25]),[20,10,5]);
   expect(r.edit(unlit:true).shade([0,0,-1],1,[100,50,25]),[100,50,25]);
   final d=MeshDocument.initial().withRender(r);expect(MeshDocument.parse(d.toJson()).toJson(),d.toJson());
   expect(d.translate({0},0,.1).render!.toJson(),r.toJson());
   expect(()=>MeshRenderSettings.parse({...r.toJson(),'roughness':1.01}),throwsFormatException);
   expect(()=>MeshRenderSettings.parse({...r.toJson(),'unlit':1}),throwsFormatException);
 });
 test('render settings persisted independently of orbit and geometry',(){
   final d=MeshDocument.initial();expect(d.toJson().containsKey('render'),isFalse);
   final r=const MeshRenderSettings().edit(perspective:true,pitch:30,yaw:45,lightYaw:90,lightPitch:0,ambient:.6);
   final edited=d.withRender(r);expect(MeshDocument.parse(edited.toJson()).toJson(),edited.toJson());
   expect(edited.translate({0},0,.1).render!.toJson(),r.toJson());
   expect(edited.edit(primitive:'sphere').render!.toJson(),r.toJson());
   expect(edited.withRender(null).toJson(),d.toJson());
   expect(()=>MeshDocument.parse({...d.toJson(),'render':null}),throwsFormatException);
   expect(()=>MeshRenderSettings.parse({...r.toJson(),'ambient':1.1}),throwsFormatException);
   expect(()=>MeshRenderSettings.parse({...r.toJson(),'pitch':double.nan}),throwsFormatException);
   expect(r.light[0],closeTo(1,1e-12));expect(r.light[1],closeTo(0,1e-12));
   const size=Size(960,540);expect(r.project([1,0,6],size).dx,closeTo(627.2,1e-8));
   expect(r.project([1,0,-6],size).dx,lessThan(572));
   expect(const MeshView().project([1,0,6],size),const Offset(572,270));
 });
 test('independent connected parts, transforms, duplication and deletion',(){
   final d=MeshDocument.initial().edit(rotation:[0,0,0]);
   final added=d.appendPrimitive('pyramid');expect(added.components.map((g)=>g.length),[8,5]);expect(added.faces.length,18);expect(added.vertices.take(8),d.vertices);
   final two=d.duplicateParts({0},0,2.5);
   expect(two.components,[List.generate(8,(i)=>i),List.generate(8,(i)=>i+8)]);
   expect(two.faces.length,24);expect(two.vertices.length,16);
   final moved=two.translate(two.selectionVertices(MeshMode.part,{1}),1,.25);
   expect(moved.vertices.take(8),d.vertices);expect(moved.vertices[8][1],closeTo(-.75,1e-9));
   final rotated=two.transformParts({1},2,90,scaling:false);
   expect(rotated.vertices.take(8),d.vertices);expect(rotated.vertices[8][0],closeTo(3.5,1e-9));expect(rotated.vertices[8][1],closeTo(-1,1e-9));
   final scaled=two.transformParts({1},0,.5,scaling:true);expect(scaled.vertices[8][0],closeTo(2,1e-9));
   expect(two.deleteParts({1}).vertices,d.vertices);expect(two.deleteParts({1}).faces,d.faces);
   expect(()=>two.deleteParts({0,1}),throwsFormatException);expect(()=>two.duplicateParts({0},0,100),throwsFormatException);
   expect(MeshDocument.parse(rotated.toJson()).toJson(),rotated.toJson());
   expect(meshPick(two,MeshMode.part,const Offset(480,250),const Size(960,540)),0);
   expect(meshPick(two,MeshMode.part,const Offset(710,250),const Size(960,540)),1);
 });
 test('coincident disconnected vertices stay separate and loose vertices do not form parts',(){
   final d=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[0,1,0],[0,0,0],[1,0,0],[0,1,0],[4,4,4]],[[0,1,2],[3,4,5]]);
   expect(d.components,[[0,1,2],[3,4,5]]);expect(d.deleteParts({0}).vertices.length,3);
 });
  test('expanded shared geometry limits and invalid overflow',(){
    final m=MeshDocument.initial();final vertices=List<List<double>>.generate(MeshDocument.maxVertices,(i)=>[i==1?1.0:0.0,i==2?1.0:0.0,0.0]);
    final faces=List<List<int>>.generate(MeshDocument.maxFaces,(_)=>[0,1,2]);
    final d=m.geometry(vertices,faces);expect(d.vertices.length,4096);expect(d.faces.length,8192);
    expect(()=>m.geometry([...vertices,[0.0,0.0,0.0]],faces),throwsFormatException);
    expect(()=>m.geometry(vertices,[...faces,[0,1,2]]),throwsFormatException);
  });

 test('AVSM geometry, bounds and rotation',(){
   final d=MeshDocument.initial();expect(d.vertices.length,8);expect(d.faces.length,12);expect(MeshDocument.parse(d.toJson()).toJson(),d.toJson());
   final p=d.edit(primitive:'pyramid');expect(p.vertices.length,5);expect(p.faces.length,6);
   final v=d.edit(rotation:[0,90,0]).transform([1,0,0]);expect(v[0],closeTo(0,1e-9));expect(v[2],closeTo(-1,1e-9));
   expect(()=>MeshDocument.parse({...d.toJson(),'scale':[0,1,1]}),throwsFormatException);
   expect(PreviewGeometry.sourceSize({'kind':'model3d','source_size':[960,540]}),const Size(960,540));
 });
 test('indexed geometry, local translation and extrusion round trip',(){
   final d=MeshDocument.initial().edit(rotation:[0,0,0]);
   final moved=d.translate({0,1},0,.1);
   expect(moved.custom,isTrue);expect(moved.vertices[0][0],closeTo(-.9,1e-9));expect(moved.vertices[1][0],closeTo(1.1,1e-9));expect(moved.vertices[2],d.vertices[2]);
   expect(moved.faces,d.faces);expect(MeshDocument.parse(moved.toJson()).toJson(),moved.toJson());
   final extruded=d.extrude(8,.25);expect(extruded.vertices.length,11);expect(extruded.faces.length,18);expect(extruded.faces[8],[8,9,10]);
   final counts=<String,int>{};for(final f in extruded.faces){for(var i=0;i<3;i++){final pair=[f[i],f[(i+1)%3]]..sort();final k=pair.join(':');counts[k]=(counts[k]??0)+1;}}expect(counts.values.every((x)=>x==2),isTrue);
   expect(()=>d.translate({0},0,10),throwsFormatException);expect(()=>d.geometry(d.vertices,[[0,0,1]]),throwsFormatException);expect(()=>d.geometry(d.vertices,[[0,1,100]]),throwsFormatException);
   expect(extruded.edit(rgb:[1,2,3]).vertices,extruded.vertices);expect(extruded.edit(primitive:'cube').custom,isFalse);expect(d.custom,isFalse);
 });
 test('closed cylinder and sphere, shared indices and outward normals',(){
   for(final spec in [('cylinder',26,48),('sphere',62,120)]){
     final d=MeshDocument.initial().edit(primitive:spec.$1);expect(d.vertices.length,spec.$2);expect(d.faces.length,spec.$3);
     final directed=<String,int>{};for(final f in d.faces){final n=MeshDocument.normal(d.vertices,f);final a=d.vertices[f.first];expect(n[0]*a[0]+n[1]*a[1]+n[2]*a[2],greaterThan(0));for(var j=0;j<3;j++){final k='${f[j]}:${f[(j+1)%3]}';directed[k]=(directed[k]??0)+1;}}
     for(final e in directed.entries){expect(e.value,1);expect(directed[e.key.split(':').reversed.join(':')],1);}expect(MeshDocument.parse(d.toJson()).toJson(),d.toJson());
   }
 });
 test('multi-select deduplicates shared vertices and centroid subdivision preserves boundaries',(){
   final d=MeshDocument.initial();final selected=d.selectionVertices(MeshMode.face,{0,1});expect(selected,{0,1,2,3});final moved=d.translate(selected,0,.1);expect(moved.vertices[0][0],closeTo(-.9,1e-9));expect(moved.vertices[4],d.vertices[4]);
   final split=d.subdivideFaces({0,1});expect(split.vertices.length,10);expect(split.faces.length,16);expect(split.faces[0],[0,1,8]);expect(split.faces[1],[0,2,9]);expect(split.vertices[8],[1/3,-1,-1/3]);
   final counts=<String,int>{};for(final f in split.faces){for(var i=0;i<3;i++){final pair=[f[i],f[(i+1)%3]]..sort();final k=pair.join(':');counts[k]=(counts[k]??0)+1;}}expect(counts.values.every((x)=>x==2),isTrue);
   expect(MeshDocument.parse(split.toJson()).toJson(),split.toJson());expect(()=>d.subdivideFaces({12}),throwsFormatException);expect(()=>d.subdivideFaces({}),throwsFormatException);expect(()=>d.selectionVertices(MeshMode.edge,{100}),throwsFormatException);
   var refined=d.edit(primitive:'sphere');
   for(var step=0;step<8;step++){
     final selected={for(var i=0;i<refined.faces.length;i++)i};
     if(refined.vertices.length+selected.length>MeshDocument.maxVertices||refined.faces.length+2*selected.length>MeshDocument.maxFaces){
       final before=refined.toJson();expect(()=>refined.subdivideFaces(selected),throwsFormatException);expect(refined.toJson(),before);return;
     }
     final previous=refined;refined=previous.subdivideFaces(selected);expect(refined.faces.length,previous.faces.length*3);expect(refined.vertices.length,previous.vertices.length+selected.length);
   }
   fail('Subdivision did not reach the configured geometry budget');
 });
 test('projected face picking selects front surface',(){
   final d=MeshDocument.initial().edit(rotation:[0,0,0]);const size=Size(960,540);
   final hit=meshPick(d,MeshMode.face,const Offset(480,250),size);expect(hit,isNotNull);expect(d.faces[hit!].every((i)=>d.vertices[i][2]==1),isTrue);
   expect(meshPick(d,MeshMode.face,const Offset(5,5),size),isNull);
   final v=meshPick(d,MeshMode.vertex,meshProject(d.vertices[6],size),size);expect(v,6);
 });
 test('editor view does not alter material; projection and picking share camera',(){
   final d=MeshDocument.initial().edit(rotation:[0,0,0]);final before=d.toJson();const size=Size(960,540);
   const back=MeshView(yaw:180,zoom:2,pan:Offset(31,-17));
   final point=back.project(back.transform([.2,.3,-1]),size);
   final face=meshPick(d,MeshMode.face,point,size,view:back);
   expect(face,isNotNull);expect(d.faces[face!].every((i)=>d.vertices[i][2]==-1),isTrue);
   expect(d.toJson(),before);
   final side=back.localAxis(d,0,size);expect(side.dx,closeTo(-184,1e-8));
   expect(meshAxisDelta(side*.25,side),closeTo(.25,1e-9));
   expect(meshAxisDelta(Offset(20,0),back.localAxis(d,2,size)),isNull);
 });
 test('local-axis drag respects object rotation and nonuniform scale',(){
   final d=MeshDocument.initial().edit(rotation:[25,35,14],scale:[.7,1.2,1.4]);
   const view=MeshView(yaw:43,pitch:21,zoom:3,pan:Offset(12,34));const size=Size(960,540);
   for(var i=0;i<3;i++){
     final a=view.localAxis(d,i,size);final amount=meshAxisDelta(a*.2,a);expect(amount,closeTo(.2,1e-9));
     final moved=d.translate({0,1},i,amount!);
     final delta=view.project(view.transform(moved.transform(moved.vertices[0])),size)-view.project(view.transform(d.transform(d.vertices[0])),size);
     expect((delta-a*.2).distance,lessThan(1e-8));expect(moved.vertices[2],d.vertices[2]);
   }
 });
 testWidgets('primitive editor cancel does not commit', (tester) async {
   final d=MeshDocument.initial();MeshDocument? result;
   await tester.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(onPressed:()async{result=await showDialog<MeshDocument>(context:c,builder:(_)=>MeshEditor(initial:d));},child:const Text('open')))));
   await tester.tap(find.text('open'));await tester.pumpAndSettle();await tester.tap(find.text('四角錐'));await tester.pumpAndSettle();await tester.tap(find.text('取消'));await tester.pumpAndSettle();expect(result,isNull);expect(d.primitive,'cube');
 });
 testWidgets('mesh editor remains bounded on a narrow screen', (tester) async {
   await tester.binding.setSurfaceSize(const Size(360,640));
   addTearDown(()=>tester.binding.setSurfaceSize(null));
   final d=MeshDocument.initial();
   await tester.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(onPressed:()=>showDialog<MeshDocument>(context:c,builder:(_)=>MeshEditor(initial:d)),child:const Text('open')))));
   await tester.tap(find.text('open'));await tester.pumpAndSettle();
   expect(tester.takeException(),isNull);expect(find.text('取消').hitTestable(),findsOneWidget);
   await tester.tap(find.text('取消'));await tester.pumpAndSettle();expect(tester.takeException(),isNull);
 });
 test('material slot roundtrip, validation and face ancestry',(){
   final d=MeshDocument.initial().addMaterial().updateMaterial(1,MeshMaterial([12,34,56],unlit:true)).assignMaterial({8,9},1);
   expect(d.slotAt(8),1);expect(d.slotAt(0),0);expect(d.materialAt(8)!.rgb,[12,34,56]);
   expect(MeshDocument.parse(d.toJson()).toJson(),d.toJson());
   expect(d.translate({0},0,.1).faceSlots,d.faceSlots);
   final split=d.subdivideFaces({8});expect(split.faceSlots.skip(12),[1,1]);
   final cap=d.extrude(8,.25);expect(cap.faceSlots.skip(12),List.filled(6,1));
   final two=d.duplicateParts({0},0,.5);expect(two.faceSlots.skip(12),d.faceSlots);
   expect(two.deleteParts({0}).faceSlots,d.faceSlots);
   expect(d.appendPrimitive('cube').faceSlots.skip(12),List.filled(12,0));
   final three=d.addMaterial().assignMaterial({0},2).removeMaterial(1);expect(three.slotAt(8),0);expect(three.slotAt(0),1);
   expect(d.removeMaterial(1).toJson().containsKey('palette'),isFalse);
   expect(()=>d.assignMaterial({99},1),throwsFormatException);
   expect(()=>d.withPalette(d.slots,[1]),throwsFormatException);
   expect(()=>d.withPalette(d.slots,List.filled(12,2)),throwsFormatException);
   expect(()=>d.geometry(d.vertices,[d.faces.first]),throwsFormatException);
   expect(d.edit(primitive:'pyramid').slots,isEmpty);
 });
}
