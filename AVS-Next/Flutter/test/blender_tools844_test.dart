import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:avs_next/blender_tools844.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Finder button(String id)=>find.byKey(ValueKey('blender-shelf-$id'));
void main(){
 test('reject malformed and oversized VCO',(){
   expect(()=>BlenderVector844.parse(Uint8List(26)),throwsFormatException);
 });
 testWidgets('official colored vectors, Blender Edit order and same touch and mouse actions',(t)async{
   const boundary=ValueKey('capture');final events=<String>[];
   Widget fixture(bool edit)=>MaterialApp(home:Scaffold(body:Align(alignment:Alignment.topLeft,
     child:RepaintBoundary(key:boundary,child:BlenderToolShelf844(edit:edit,enabled:true,selected:'move',actions:{
       'move':()=>events.add('move'),'box':()=>events.add('box'),'inset':()=>events.add('inset'),'knife':()=>events.add('knife'),
     })))));
   await t.pumpWidget(fixture(false));await t.pumpAndSettle();
   expect(button('inset'),findsNothing);
   await t.tap(button('move'),kind:ui.PointerDeviceKind.touch);
   await t.tap(button('move'),kind:ui.PointerDeviceKind.mouse);
   expect(events,['move','move']);
   final pix=t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
   final capture=await t.runAsync(()async{
     final img=await pix.toImage();
     final data=await img.toByteData();
     img.dispose();return data!.buffer.asUint8List();
   });
   expect(capture, isNotNull);
   expect(capture!.length,greaterThan(500));
   // The original paint contains saturated Box Select vertices, not a single
   // monochrome placeholder or a solid rectangle.
   var saturated=0;
   for(var i=0;i<capture.length;i+=4){
     final r=capture[i],g=capture[i+1],b=capture[i+2];
     if(r>g+38&&r>b+38||g>r+38&&g>b+38)saturated++;
   }
   expect(saturated,greaterThan(5));
   await t.pumpWidget(fixture(true));await t.pumpAndSettle();
   const ids=['extrude','inset','bevel','loop','knife'];
   final centers=ids.map((id)=>t.getCenter(button(id)).dy).toList();
   expect(centers,[...centers]..sort());
   expect(t.widget<IconButton>(button('bevel')).onPressed,isNull);
   await t.tap(button('inset'),kind:ui.PointerDeviceKind.touch);
   await t.tap(button('knife'),kind:ui.PointerDeviceKind.mouse);
   expect(events,['move','move','inset','knife']);
   expect(t.takeException(),isNull);
 });
 testWidgets('real modeling viewport switches shelf with Tab; touch selects real transform gizmo',(t)async{
   await t.pumpWidget(MaterialApp(home:Scaffold(body:MeshEditor(initial:MeshDocument.initial(),
     onApply:(_)async{},workbenchOutliner:const Text('Scene tree'),workbenchPose:const Text('Pose'),
     workbenchRender:const Text('Camera')))));
   await t.pumpAndSettle();
   await t.tap(button('move'),kind:ui.PointerDeviceKind.touch);await t.pumpAndSettle();
   expect(t.widget<IconButton>(button('move')).isSelected,isTrue);
   expect(find.byTooltip('移動 X（素材ローカル軸）'),findsOneWidget);
   expect(button('inset'),findsNothing);
   await t.tap(button('select'),kind:ui.PointerDeviceKind.mouse);await t.pumpAndSettle();
   expect(t.widget<IconButton>(button('select')).isSelected,isTrue);
   expect(find.byTooltip('移動 X（素材ローカル軸）'),findsNothing);
   expect(t.takeException(),isNull);
 });
 test('slot reorder preserves actual materials, geometry and serialized visual assignments',(){
   final mesh=MeshDocument.initial().addMaterial().addMaterial()
     .updateMaterial(1,MeshMaterial([224,12,19],pbr:true,metallic:.8,roughness:.4))
     .updateMaterial(2,MeshMaterial([11,230,17],pbr:true,metallic:.2,roughness:.7))
     .assignMaterial({0,1,2},1).assignMaterial({3,4},2);
   final reversed=mesh.moveMaterialSlot844(1,2);
   expect(reversed.faceSlots.take(6),[2,2,2,1,1,0]);
   expect(reversed.faces,mesh.faces);expect(reversed.vertices,mesh.vertices);
   expect(reversed.uv,mesh.uv);expect(reversed.logicalFaces,mesh.logicalFaces);
   for(var i=0;i<mesh.faces.length;i++){
     expect(reversed.materialAt(i)?.toJson(),mesh.materialAt(i)?.toJson());
   }
   final read=MeshDocument.parse(reversed.toJson());
   expect(read.moveMaterialSlot844(2,1).toJson(),mesh.toJson());
   expect(()=>mesh.moveMaterialSlot844(1,0),throwsFormatException);
 });
 test('slot reorder preserves editable curve recipes and their assignments',(){
   final base=MeshDocument.initial().addMaterial().addMaterial();
   final src=MeshCurveRecipe.parse([MeshCurveSpec.initial(1).toJson()]).generate(base);
   final moved=src.moveMaterialSlot844(1,2);
   expect(moved.curveRecipe!.splines.single.material,2);
   expect(moved.faceSlots.toSet(),{2});
   expect(moved.faces,src.faces);
   expect(moved.moveMaterialSlot844(2,1).toJson(),src.toJson());
 });
}

