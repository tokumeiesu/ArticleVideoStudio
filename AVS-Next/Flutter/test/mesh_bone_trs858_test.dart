import 'dart:convert';
import 'package:avs_next/mesh_gltf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  final b=MeshDocument.initial().edit(rotation:[0,0,0]);
  final rig=MeshArmature.empty().add(null,'Root',[0,0,0]).add(1,'Child',[0,1,0]);
  final u=b.withArmature(rig), staticTrs=const BoneTrs858([.4,0,0],[1.4,1,.8]);
  final skin=MeshSkin.bind(u), d=u.withSkin(skin);
  test('parent TRS moves child, full poses interpolate, persisted Basis stays untouched',(){
    final after=skin.transform858(1,staticTrs).rotate(1,[0,0,90]);
    final child=after.frames(rig)[2]!.$1;
    expect(child[0],closeTo(-.6,1e-9));expect(child[1],closeTo(0,1e-9));
    final stored=d.withSkin(skin.putBoneKey857(1,0,[0,0,0],ease:ShapeEase853.linear)
      .putBoneKey857(1,1000000,[0,0,90],trs:staticTrs));
    final loaded=MeshDocument.parse(stored.toJson());
    final mid=loaded.skin!.at857(500000);
    expect(mid.pose[1]![2],45);expect(mid.trs858[1]!.location,[.2,0,0]);expect(mid.trs858[1]!.scale,[1.2,1,.9]);
    expect(loaded.evaluate855(500000).vertices,d.withSkin(mid).evaluated.vertices);
    expect(loaded.vertices,b.vertices);
    expect(MeshDocument.parse(d.withSkin(after).toJson()).skin!.trs858[1]!.scale,[1.4,1,.8]);
    final withWeight=after.setWeight(0,1,.8);
    expect(withWeight.trs858[1]!.location,[.4,0,0]);
  });
  test('rotation-only data defaults to neutral TRS and invalid transform is rejected',(){
    final legacy=d.withSkin(skin.putBoneKey857(1,0,[0,0,10]));
    final old=MeshDocument.parse(legacy.toJson());
    expect(old.skin!.at857(0).trs858[1]!.identity,isTrue);
    final bad=d.toJson();
    (bad['skin'] as Map)['trs858']=[[1,{'location':[0,0,0],'scale':[1,0,1]}]];
    expect(()=>MeshDocument.parse(bad),throwsFormatException);
  });
  test('static GLTF contains full joint transforms; animated export fails without dropping keys',(){
    final posed=d.withSkin(skin.transform858(1,staticTrs));
    final map=jsonDecode(utf8.decode(MeshGltf.encode(posed,binary:false))) as Map;
    final root=(map['nodes'] as List).whereType<Map>().firstWhere((n)=>n['name']=='Root');
    expect(root['translation'],[.4,0,0]);
    expect(root['scale'],[1.4,1,.8]);
    final animated=posed.withSkin(posed.skin!.putBoneKey857(1,0,[0,0,0]));
    expect(()=>MeshGltf.encode(animated),throwsFormatException);
  });
  testWidgets('location and scale tabs both feed one I key',(t)async{
    MeshDocument? saved;
    await t.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(onPressed:()async{
      saved=await openMeshSkin(c,d,const MeshView(),clock857:ShapeClock853(800000,0,2000,0,1000,(_){}));
    },child:const Text('pose')))));
    await t.tap(find.text('pose'));await t.pumpAndSettle();
    for(final p in [(0,.3),(2,1.5)]){
      final c=find.byKey(ValueKey('bone-channel858-${p.$1}'));
      await t.ensureVisible(c);await t.tap(c);await t.pumpAndSettle();
      final s=find.byKey(ValueKey('bone-transform858-${p.$1}-0'));
      await t.ensureVisible(s);t.widget<Slider>(s).onChanged!(p.$2);await t.pumpAndSettle();
    }
    await t.sendKeyEvent(LogicalKeyboardKey.keyI);await t.pumpAndSettle();
    await t.ensureVisible(find.text('確定'));await t.tap(find.text('確定'));await t.pumpAndSettle();
    final k=saved!.skin!.animation857[1]!.single;
    expect(k.us,800000);expect(k.trs.location,[.3,0,0]);expect(k.trs.scale,[1.5,1,1]);
    expect(t.takeException(),isNull);
  });
}