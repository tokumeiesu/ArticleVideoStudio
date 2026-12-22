import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  final basis=MeshDocument.initial().edit(rotation:[0,0,0]);
  final rig=MeshArmature.empty().add(null,'Root',[0,0,0]);
  final smile=MeshShapeKey852('Smile',0,false,basis.vertices.map((p)=>p[1]>0?[.8,0.0,0.0]:[0.0,0.0,0.0]),
    animation:const [ShapeFrame853(0,0,ShapeEase853.linear),ShapeFrame853(1000000,1,ShapeEase853.linear)]);
  final source=basis.withArmature(rig).withShapes852([smile]);
  final skin=MeshSkin.bind(source).rotate(1,[0,0,90]);
  final array=MeshModifier.parse({'kind':'array','axis':2,'offset':.6,'count':2,'enabled':true});
  test('animated shape before FK pose, array after pose with stable weights and Basis',(){
    final d=source.withModifiers([array]).withSkin(skin), saved=MeshDocument.parse(d.toJson());
    final first=saved.boundPreview855(0),mid=saved.boundPreview855(500000);
    expect(first.vertices[4][1],closeTo(-1,1e-9));
    expect(mid.vertices[4][1],closeTo(-.6,1e-9));
    expect(mid.vertices[4][0],closeTo(-1,1e-9));
    expect(mid.faces,basis.faces);
    expect(saved.atShapeTime853(500000).vertices.length,16);
    expect(saved.atShapeTime853(500000).faces.length,24);
    expect(saved.skin!.rows.length,basis.vertices.length);
    expect(saved.vertices,basis.vertices);
    expect(saved.shapeKeys852.single.animation.length,2);
    expect(()=>saved.applyFirstModifier(),throwsFormatException);
  });
  test('edit target in Basis, unbind or mute without destroying other stages',(){
    final d=source.withSkin(skin).withModifiers([array]);
    final target=d.targetShape852(0);
    expect(target.skin,isNull);expect(target.modifiers,isEmpty);
    expect(target.vertices[4][0],closeTo(-.2,1e-9));
    final changed=d.captureShape852(0,target.translate({4},0,.2));
    expect(changed.shapeKeys852.single.deltas[4][0],closeTo(1,1e-9));
    expect(changed.skin!.rows,d.skin!.rows);
    expect(changed.modifiers.length,1);
    expect(changed.withSkin(null).evaluate855(1000000).vertices.first,basis.vertices.first);
    final muted=changed.withShapes852([changed.shapeKeys852.single.edit(muted:true)]);
    expect(muted.boundPreview855(1000000).vertices[4][1],closeTo(-1,1e-9));
  });
  testWidgets('pose dialog exposes post-stack preview without invalid vertex selection',(t)async{
    final d=source.withSkin(skin).withModifiers([array]);
    await t.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(onPressed:()=>openMeshSkin(c,d,const MeshView(),time855:500000),child:const Text('pose')))));
    await t.tap(find.text('pose'));await t.pumpAndSettle();
    await t.ensureVisible(find.text('後段モディファイアの結果を表示'));
    await t.tap(find.text('後段モディファイアの結果を表示'));await t.pumpAndSettle();
    expect(find.text('頂点を選ぶときはオフに戻します'),findsOneWidget);
    final surface=t.getSize(find.byKey(const ValueKey('character-pose-surface856')));
    expect(surface.width,greaterThan(300));
    expect(surface.height,greaterThan(140));
    expect(t.takeException(),isNull);
  });
}
