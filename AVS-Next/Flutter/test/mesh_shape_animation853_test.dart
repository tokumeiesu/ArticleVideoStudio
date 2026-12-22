import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/scene_key_track846.dart';

void main(){
  final base=MeshDocument.initial();
  final shape=MeshShapeKey852('Lift',0,false,base.vertices.map((v)=>[0.0,v[1]>0?1.0:0.0,0.0]),
    animation:const [ShapeFrame853(0,0,ShapeEase853.linear),ShapeFrame853(1000000,1,ShapeEase853.constant),ShapeFrame853(2000000,.3,ShapeEase853.smooth)]);
  test('constant, linear, smooth, persistence and unchanged Basis',(){
    final doc=MeshDocument.parse(base.withShapes852([shape]).toJson()), k=doc.shapeKeys852.single;
    expect(k.valueAt853(500000),.5);expect(k.valueAt853(1750000),1);
    expect(k.valueAt853(2000000),.3);
    expect(doc.atShapeTime853(500000).vertices[4][1],1.5);
    expect(doc.vertices[4][1],1);
    final smooth=k.edit(animation:const [ShapeFrame853(0,0,ShapeEase853.smooth),ShapeFrame853(1000000,1,ShapeEase853.linear)]);
    expect(smooth.valueAt853(250000),.15625);
    expect(()=>doc.withShapes852([k.edit(animation:[k.animation[0],k.animation[0]])]),throwsFormatException);
    expect(k.putFrame853(1000000,.4).animation[1].value,.4);
  });
  test('clip source timing and shared markers account for offset/trim/rate',(){
    final node={'id':'obj','start':300,'duration':1400,'source_in':200,'asset':'asset'};
    final snapshot={'tick':600,'project':{'tick_rate':1000},'preview':[{'id':'obj','kind':'model3d','source_time':[500,1000]}]};
    int? seek;
    final clock=ShapeClock853.from(snapshot,node,seek:(t)=>seek=t);
    expect(clock.us,500000);
    clock.jump(1000000);expect(seek,1100);
    final project={'assets':[{'id':'asset','legacy':{'shape_key_times853':[0,500000,1000000,2000000]}}]};
    expect(timelineShapeSource853(project,node,1000),[500,1000]);
  });
  testWidgets('value diamond inserts at the shared clock; graph can change saved keys',(t)async{
    final clock=ShapeClock853(500000,100,2000,0,1000,(_){});
    MeshShapeKey852? result;
    await t.pumpWidget(MaterialApp(home:Scaffold(body:ShapeControls853(keyData:shape,value:.5,clock:clock,enabled:true,onChange:(k)=>result=k))));
    await t.tap(find.byTooltip('現在位置にキーを追加 (I)'));await t.pumpAndSettle();
    expect(result!.animation[1].us,500000);
    await t.tap(find.byTooltip('シェイプキーの値カーブ'));await t.pumpAndSettle();
    expect(find.text('値カーブ • Lift'),findsOneWidget);
    await t.tap(find.text('キーを削除'));await t.pumpAndSettle();
    await t.tap(find.text('カーブを確定'));await t.pumpAndSettle();
    expect(result!.animation.first.us,1000000);
  });
}
