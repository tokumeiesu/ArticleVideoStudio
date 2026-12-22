import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  final basis=MeshDocument.initial().edit(rotation:[0,0,0]);
  final rig=MeshArmature.empty().add(null,'Root',[0,0,0]).add(1,'Child',[0,1,0]);
  final unbound=basis.withArmature(rig);
  final skin=MeshSkin.bind(unbound);
  final d=unbound.withSkin(skin);
  final track=skin.putBoneKey857(1,0,[0,0,0],ease:ShapeEase853.linear)
    .putBoneKey857(1,1000000,[0,0,90])
    .putBoneKey857(2,100000,[0,0,10],ease:ShapeEase853.constant)
    .putBoneKey857(2,900000,[0,0,40]);
  test('both local tracks evaluate on source time before modifiers, preserve Basis and round-trip',(){
    final saved=MeshDocument.parse(d.withSkin(track).toJson());
    expect(saved.skin!.at857(500000).pose[1],[0,0,45]);
    expect(saved.skin!.at857(500000).pose[2],[0,0,10]);
    expect(saved.skin!.at857(500).pose[2],[0,0,10]);
    expect(saved.skin!.at857(1200000).pose[2],[0,0,40]);
    expect(saved.atShapeTime853(500000).vertices,isNot(saved.vertices));
    expect(saved.atShapeTime853(500000).vertices,saved.withSkin(track.at857(500000)).evaluated.vertices);
    expect(saved.skin!.setWeight(0,1,.6).animation857.keys,[1,2]);
    expect(saved.vertices,d.vertices);
    expect(saved.skin!.removeBoneKey857(1,0).removeBoneKey857(1,1000000).animation857.keys,[2]);
  });
  test('duplicate timestamps, out-of-range rotations, orphan joints are rejected',(){
    for(final frames in [
      [{'joint':1,'keys':[{'us':0,'rotation':[0,0,0],'ease':'linear'},{'us':0,'rotation':[1,1,1],'ease':'linear'}]}],
      [{'joint':1,'keys':[{'us':0,'rotation':[0,0,400],'ease':'linear'}]}],
      [{'joint':3,'keys':[{'us':0,'rotation':[0,0,0],'ease':'linear'}]}],
    ]){
      final js=d.toJson();
      (js['skin'] as Map)['animation857']=frames;
      expect(()=>MeshDocument.parse(js),throwsFormatException);
    }
  });
  testWidgets('pose insertion by I, next key on shared clock, touch deletion, and modal commit',(t)async{
    var saved=d.withSkin(track);int? jumped;var us=500000;
    await t.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(onPressed:()async{
      final next=await openMeshSkin(c,saved,const MeshView(),clock857:ShapeClock853(us,500,2000,200,1000,(x)=>jumped=x));
      if(next!=null)saved=next;
    },child:const Text('pose')))));
    Future<void> open()async{await t.tap(find.text('pose'));await t.pumpAndSettle();}
    Finder key(String x)=>find.byKey(ValueKey(x));
    await open();await t.ensureVisible(key('bone-key-insert857'));
    await t.sendKeyEvent(LogicalKeyboardKey.keyI);await t.pumpAndSettle();
    expect(t.widget<IconButton>(key('bone-key-delete857')).onPressed,isNotNull);
    final next=find.byTooltip('次の姿勢キーへ');
    await t.ensureVisible(next);await t.tap(next);await t.pumpAndSettle();
    expect(jumped,1300);expect(saved.skin!.animation857[1]!.map((k)=>k.us),[0,500000,1000000]);
    expect(saved.skin!.animation857[1]![1].rotation,[0,0,45]);
    us=1000000;await open();await t.ensureVisible(key('bone-key-delete857'));
    await t.tap(key('bone-key-delete857'));await t.pumpAndSettle();
    await t.ensureVisible(find.text('確定'));await t.tap(find.text('確定'));await t.pumpAndSettle();
    expect(saved.skin!.animation857[1]!.map((k)=>k.us),[0,500000]);
    expect(t.takeException(),isNull);
  });
}