import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
 final base=MeshDocument.initial();
 final source=MeshArmature.empty().add(null,'Pelvis',[0,0,0]).add(1,'UpperArm',[0,0,1]);
 final target=MeshArmature.empty().add(null,'Hips',[0,0,0]).add(1,'Sleeve',[2,0,0]);
 final from=base.withArmature(source);
 final dst=base.withArmature(target);
 final skin=MeshSkin.bind(dst);
 final first=MeshSkin.bind(from).putBoneKey857(2,0,[0,0,0],ease:ShapeEase853.linear);
 final moving=first.putBoneKey857(2,1000000,[0,0,80],trs:const BoneTrs858([0,0,.35],[1,1,1]));
 final action=BoneLayer860(const BoneStrip859('Reach',0,1000000,0,1,100,false),moving.animation857,0,0,100);
 final original=BoneActionExchange861.encode(action,source);
 test('transfers explicit hierarchy; corrects rest direction and local length without touching source',(){
   final layer=BoneRetarget862.bake(source,target,action,{1:1,2:2},scaleMotion:true,budget:8192);
   final key=layer.tracks[2]!.last;
   expect(key.rotation[0],closeTo(80,1e-6));
   expect(key.rotation[1],closeTo(0,1e-6));
   expect(key.rotation[2],closeTo(0,1e-6));
   expect(key.trs.location[0],closeTo(.7,1e-6));
   final direct=BoneRetarget862.bake(source,target,action,{1:1,2:2},scaleMotion:false,budget:8192);
   expect(direct.tracks[2]!.last.trs.location[0],closeTo(.35,1e-6));
   expect(action.tracks[2]!.last.rotation,[0.0,0.0,80.0]);
   expect(BoneActionExchange861.encode(action,source),original);
   expect(MeshDocument.parse(dst.withSkin(skin.withLayers860([layer])).toJson()).skin!.layers860.single.strip.name,'Reach');
 });
 test('rejects duplicate, wrong hierarchy, incompatible scale, ambiguous reversed rest axis, and exhausted budget',(){
   for(final pair in [{2:2},{1:1,2:1},{1:2,2:1}]){
     expect(()=>BoneRetarget862.bake(source,target,action,pair,scaleMotion:true,budget:8192),throwsFormatException);
   }
   expect(()=>BoneRetarget862.bake(source,target,action,{1:1,2:2},scaleMotion:true,budget:1),throwsFormatException);
   expect(()=>BoneRetarget862.bake(source,target.move(2,[0,0,-1]),action,{1:1,2:2},scaleMotion:true,budget:8192),throwsFormatException);
   final stretched=first.putBoneKey857(2,1000000,[0,0,80],trs:const BoneTrs858([0,0,0],[1,1,2]));
   final bad=BoneLayer860(action.strip,stretched.animation857,0,0,100);
   expect(()=>BoneRetarget862.bake(source,target,bad,{1:1,2:2},scaleMotion:true,budget:8192),throwsFormatException);
 });
 testWidgets('clipboard -> explicit mapping -> preview -> bake on another armature', (t)async {
   final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
   messenger.setMockMethodCallHandler(SystemChannels.platform,(m)async=>m.method=='Clipboard.getData'?{'text':original}:null);
   addTearDown(()=>messenger.setMockMethodCallHandler(SystemChannels.platform,null));
   var doc=dst.withSkin(skin);
   await t.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(onPressed:()async{
     doc=await openMeshSkin(c,doc,const MeshView(),clock857:ShapeClock853(0,0,4000,0,1000,(_){}))??doc;
   },child:const Text('target')))));
   Finder k(String id)=>find.byKey(ValueKey(id));
   Future<void> tap(Finder f)async{await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();}
   await tap(find.text('target'));await tap(k('stack-open860'));await tap(k('action-paste861'));
   await tap(k('retarget-preview862'));expect(k('retarget-error862'),findsOneWidget);
   await tap(k('retarget-map862-1-0'));await tap(find.text('Hips #1').last);
   await tap(k('retarget-map862-2-0'));await tap(find.text('Sleeve #2').last);
   await tap(k('retarget-preview862'));expect(k('retarget-error862'),findsNothing);
   await tap(find.text('終端'));
   await tap(k('retarget-apply862'));await tap(k('layer-save860'));await tap(k('layer-apply860'));
   await tap(find.text('確定'));
   expect(doc.skin!.layers860.single.tracks[2]!.last.trs.location[0],closeTo(.7,1e-6));
   expect(doc.skin!.layers860.single.tracks[2]!.last.rotation[0],closeTo(80,1e-6));
   expect(doc.skin!.animation857,isEmpty);
   expect(t.takeException(),isNull);
 });
}
