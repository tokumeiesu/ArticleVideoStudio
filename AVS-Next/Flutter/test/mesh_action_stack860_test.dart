import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
void main(){
  final m=MeshDocument.initial(),r=MeshArmature.empty().add(null,'Root',[0,0,0]),u=m.withArmature(r);
  final s=MeshSkin.bind(u),walk=s.putBoneKey857(1,0,[0,0,0],ease:ShapeEase853.linear).putBoneKey857(1,1000000,[0,0,0]);
  final turn=s.putBoneKey857(1,0,[0,0,90],ease:ShapeEase853.linear).putBoneKey857(1,1000000,[0,0,90],trs:const BoneTrs858([.4,0,0],[1.2,1,1]));
  BoneLayer860 clip(String name,MeshSkin skin,int at,{int fade=0})=>BoneLayer860(BoneStrip859(name,0,1000000,at,1,100,false),skin.animation857,fade,0,100);
  final a=clip('Walk',walk,0),b=clip('Turn',turn,500000,fade:500000),d=u.withSkin(walk.withLayers860([a,b]));
  test('actions are independent; overlap blends in order; muted and outside preserve rest',(){
    final loaded=MeshDocument.parse(d.toJson()),skin=loaded.skin!;
    expect(skin.at857(250000).pose[1]![2],0);
    expect(skin.at857(750000).pose[1]![2],45);
    expect(skin.at857(750000).trs858[1]!.location[0],.05);
    expect(skin.at857(1000000).pose[1]![2],90);
    expect(skin.at857(1500001).pose[1],isNull);
    expect(skin.withLayers860([b,a]).at857(750000).pose[1]![2],0);
    expect(skin.withLayers860([a,b.edit(muted:true)]).at857(750000).pose[1]![2],0);
    expect(skin.putBoneKey857(1,0,[0,0,130]).at857(750000).pose[1]![2],45);
    expect(loaded.evaluate855(750000).vertices,isNot(m.vertices));
    expect(()=>u.withSkin(walk.withLayers860([b.edit(fadeInUs:1000001)])),throwsFormatException);
    expect(()=>u.withSkin(walk.withLayers860(List.filled(9,b))),throwsFormatException);
  });
  testWidgets('snapshot and edit fade, then confirm without erasing original keys',(t)async{
    var saved=u.withSkin(walk);
    await t.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(onPressed:()async{
      final v=await openMeshSkin(c,saved,const MeshView(),clock857:ShapeClock853(750000,0,3000,0,1000,(_){}));if(v!=null)saved=v;
    },child:const Text('pose')))));
    Finder k(String name)=>find.byKey(ValueKey(name));
    Future<void> tap(Finder f)async{await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();}
    await tap(find.text('pose'));await tap(k('stack-open860'));await tap(k('layer-capture860'));
    await t.enterText(k('layer-in860'),'0.4');await t.enterText(k('layer-influence860'),'70');
    await tap(k('layer-save860'));await tap(k('layer-apply860'));
    expect(k('stack-edit-keys860'),findsOneWidget);
    await tap(find.text('確定'));
    expect(saved.skin!.layers860.single.fadeInUs,400000);
    expect(saved.skin!.layers860.single.influence,70);
    expect(saved.skin!.animation857[1]!.length,2);
    expect(t.takeException(),isNull);
  });
}