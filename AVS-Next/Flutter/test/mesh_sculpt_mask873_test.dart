
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mesh_sculpt_test.dart' show sheet;

void main(){
  test('Mask paint and erase affect only the hit area and attenuate every input stroke',(){
    final d=sheet(),e=MeshSculpt(d),mask=List<double>.filled(d.vertices.length,0);
    const view=MeshView(),size=Size(960,540);
    const point=[(Offset(480,270),1.0)];
    final painted=e.maskStroke873(view,size,point,mask,paint:true,strength:.75);
    expect(painted,[0.0,0.0,0.0,0.0,.75]);expect(mask,everyElement(0.0));
    final free=e.stroke(view,size,point,mode:MeshSculptMode.draw,strength:1);
    final partial=e.stroke(view,size,point,mode:MeshSculptMode.draw,strength:1,mask:painted);
    expect(free.vertices[4][2],closeTo(.06,1e-9));
    expect(partial.vertices[4][2],closeTo(.015,1e-9));
    final whole=e.maskStroke873(view,size,point,mask,paint:true,strength:1);
    expect(e.stroke(view,size,point,mode:MeshSculptMode.draw,strength:1,mask:whole),same(d));
    final erase=e.maskStroke873(view,size,point,whole,paint:false,strength:1);
    expect(erase,mask);expect(d.vertices[4][2],0);
    expect(()=>e.maskStroke873(view,size,point,[1],paint:true),throwsFormatException);
  });
  testWidgets('Mask menu: fill protects, undo restores, redo protects and invert releases', (tester)async{
    final src=sheet();
    MeshDocument? saved;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()async{saved=await openMeshSculpt(context,src,const MeshView());},
      child:const Text('Sculpt'))))));
    await tester.tap(find.text('Sculpt'));await tester.pumpAndSettle();
    final viewport=find.byWidgetPredicate((w)=>w is CustomPaint&&w.foregroundPainter.runtimeType.toString()=='_SurfaceBrushOverlay');
    final undo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Undo');
    final redo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Redo');
    final apply=find.widgetWithText(FilledButton,'適用');
    Future<void> menu(String option)async{
      await tester.tap(find.text('マスク ▾'));await tester.pumpAndSettle();
      await tester.tap(find.text(option));await tester.pumpAndSettle();
    }
    await menu('マスクをすべて塗る');
    await tester.tapAt(tester.getCenter(viewport));await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(apply).onPressed,isNull);
    await tester.tap(undo);await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(redo).onPressed,isNotNull);
    await tester.tap(redo);await tester.pumpAndSettle();
    await menu('マスクを反転');
    await tester.tapAt(tester.getCenter(viewport));await tester.pumpAndSettle();
    await tester.tap(apply);await tester.pumpAndSettle();
    expect(saved, isNotNull);expect(saved!.vertices[4][2],greaterThan(0));
  });
}
