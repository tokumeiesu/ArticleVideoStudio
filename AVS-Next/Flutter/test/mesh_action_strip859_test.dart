import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  final basis=MeshDocument.initial().edit(rotation:[0,0,0]);
  final rig=MeshArmature.empty().add(null,'Root',[0,0,0]);
  final u=basis.withArmature(rig);
  final keyed=MeshSkin.bind(u).putBoneKey857(1,0,[0,0,0],ease:ShapeEase853.linear)
    .putBoneKey857(1,1000000,[0,0,90],trs:const BoneTrs858([.4,0,0],[1.4,1,1]));
  final d=u.withSkin(keyed);
  test('strip maps offset, speed, repeat, final hold and reversal without changing direct keys',(){
    const s=BoneStrip859('Turn',0,1000000,200000,2,200,false);
    expect(s.durationUs,1000000);
    expect([0,200000,450000,700000,950000,1200000,5000000].map(s.actionUs),
      [0,0,500000,0,500000,1000000,1000000]);
    const reverse=BoneStrip859('Turn',100000,900000,200000,2,100,true);
    expect([0,200000,500000,1000000,1300000,1800000].map(reverse.actionUs),
      [900000,900000,600000,900000,600000,100000]);
    final work=MeshDocument.parse(d.withSkin(keyed.withAction859(s)).toJson());
    expect(work.skin!.at857(950000).pose[1]![2],45);
    expect(work.skin!.at857(950000).trs858[1]!.location.first,.2);
    expect(work.evaluate855(950000).vertices,d.evaluate855(500000).vertices);
    expect(work.skin!.withAction859(null).toJson(),keyed.toJson());
    expect(work.skin!.setWeight(0,1,1).strip859!.repeat,2);
  });
  test('outside keys, empty range, nonpositive speed and nontext names are rejected',(){
    for(final data in [
      const BoneStrip859('Turn',0,1000001,0,1,100,false),
      const BoneStrip859('Turn',0,0,0,1,100,false),
      const BoneStrip859('Turn',0,1000000,0,2,0,false),
      const BoneStrip859('',0,1000000,0,2,100,false),
    ]){
      expect(()=>d.withSkin(keyed.withAction859(data)),throwsFormatException);
    }
  });
  testWidgets('Push Down and reverse through pose UI, then return to editable keys',(t)async{
    var saved=d;
    await t.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(onPressed:()async{
      final next=await openMeshSkin(c,saved,const MeshView(),clock857:ShapeClock853(750000,0,3000,0,1000,(_){}));
      if(next!=null)saved=next;
    },child:const Text('pose')))));
    Finder k(String name)=>find.byKey(ValueKey(name));
    Future<void> tap(Finder f)async{await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();}
    await tap(find.text('pose'));await tap(k('action-open859'));
    await t.enterText(k('action-name859'),'Cycle A');
    await t.enterText(k('action-repeat859'),'2');
    await tap(find.text('逆再生'));
    await tap(k('action-accept859'));await tap(find.text('確定'));
    expect(saved.skin!.strip859!.name,'Cycle A');expect(saved.skin!.strip859!.reverse,true);
    expect(saved.skin!.at857(750000).pose[1]![2],22.5);
    await tap(find.text('pose'));await tap(k('action-lift859'));
    expect(k('bone-key-insert857'),findsOneWidget);
    await tap(find.text('確定'));expect(saved.skin!.strip859,isNull);
    expect(saved.skin!.animation857[1]!.length,2);
    expect(t.takeException(),isNull);
  });
}