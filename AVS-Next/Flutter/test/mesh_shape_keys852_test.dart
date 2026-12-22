import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  final basis=MeshDocument.initial();
  MeshShapeKey852 shift(String name,int axis,double value,{bool muted=false})=>
    MeshShapeKey852(name,value,muted,basis.vertices.map((v)=>List.generate(3,(a)=>a==axis?1.0:0.0)));
  test('relative contributions compose without changing Basis; save and restore',(){
    final source=basis.withShapes852([shift('X',0,.3),shift('Y',1,.5),shift('Z',2,1,muted:true)]);
    final recovered=MeshDocument.parse(source.toJson());
    expect(recovered.vertices,basis.vertices);
    expect(recovered.evaluated.vertices.first,[-.7,-.5,-1]);
    expect(recovered.evaluated.faces,basis.faces);
    expect(recovered.targetShape852(2).vertices.first,[-1,-1,0]);
    expect(recovered.withRender(const MeshRenderSettings()).shapeKeys852.length,3);
  });
  test('edited target persists independently of its activation',(){
    final source=basis.withShapes852([shift('X',0,0)]);
    final target=source.targetShape852(0).translate({0},1,.3);
    final next=source.captureShape852(0,target);
    expect(next.evaluated.vertices,basis.vertices);
    expect(next.withShapes852([next.shapeKeys852.single.edit(value:.5)]).evaluated.vertices.first,[-.5,-.85,-1]);
    expect(()=>next.geometry(basis.vertices,basis.faces.skip(1).toList()),throwsFormatException);
    expect(()=>next.withShapes852([shift('X',0,.3),shift('X',1,1)]),throwsFormatException);
  });
  testWidgets('Object Data shape list creates a selectable relative target',(t)async{
    await t.pumpWidget(MaterialApp(home:Scaffold(body:MeshEditor(initial:basis))));
    await t.ensureVisible(find.byTooltip('シェイプキーを追加'));
    await t.tap(find.byTooltip('シェイプキーを追加'));
    await t.pumpAndSettle();
    expect(find.text('Basis'),findsOneWidget);
    expect(find.text('Key 1'),findsWidgets);
    await t.ensureVisible(find.text('キー形状を編集'));
    await t.tap(find.text('キー形状を編集'));
    await t.pumpAndSettle();
    expect(find.text('シェイプキーを編集'),findsOneWidget);
  });
}
