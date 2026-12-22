
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mesh_sculpt_test.dart' show sheet;

void main(){
  test('Grab uses initial footprint, inverse view/object transforms and mask protection',(){
    final d=sheet(),b=MeshSculpt(d);
    const view=MeshView(),size=Size(960,540),first=Offset(480,270),last=Offset(498.4,260.8);
    final a=b.stroke(view,size,[(first,1.0),(last,1.0)],mode:MeshSculptMode.grab,strength:1);
    final c=b.stroke(view,size,[(first,1.0),(const Offset(480,260),1.0),(const Offset(510,260),1.0),(last,1.0)],
      mode:MeshSculptMode.grab,strength:1);
    expect(a.vertices,c.vertices);
    expect(a.vertices[4][0],closeTo(.2,1e-10));
    expect(a.vertices[4][1],closeTo(.1,1e-10));
    expect(a.vertices[4][2],0);
    expect(a.vertices.take(4),d.vertices.take(4));
    expect(b.stroke(view,size,[(first,1.0),(last,1.0)],mode:MeshSculptMode.grab,
      strength:1,mask:[0,0,0,0,1]),same(d));
    final rotated=d.edit(rotation:[0,0,90],scale:[1,1.25,1]);
    final r=MeshSculpt(rotated).stroke(view,size,[(first,1.0),(const Offset(498.4,270),1.0)],mode:MeshSculptMode.grab,strength:1);
    expect(r.vertices[4][0],closeTo(0,1e-10));
    expect(r.vertices[4][1],closeTo(-.16,1e-10));
    final v=MeshSculpt(d).stroke(const MeshView(yaw:30,pitch:20),size,[(first,1.0),(last,1.0)],
      mode:MeshSculptMode.grab,strength:1);
    final screen=const MeshView(yaw:30,pitch:20).transform(v.vertices[4]);
    expect(screen,[closeTo(.2,1e-10),closeTo(.1,1e-10),closeTo(0,1e-10)]);
  });
  testWidgets('Grab shows live translation, cancel restores, pointer up commits one undoable stroke',
      (tester)async{
    final s=sheet();MeshDocument? saved;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()async{saved=await openMeshSculpt(context,s,const MeshView());},
      child:const Text('Sculpt'))))));
    await tester.tap(find.text('Sculpt'));await tester.pumpAndSettle();
    await tester.tap(find.text('つかむ / Grab'));await tester.pumpAndSettle();
    final viewport=find.byWidgetPredicate((w)=>w is CustomPaint&&w.foregroundPainter.runtimeType.toString()=='_SurfaceBrushOverlay');
    final undo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Undo');
    final redo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Redo');
    MeshDocument displayed()=>(tester.widget<CustomPaint>(viewport).painter as MeshPainter).doc;
    var finger=await tester.startGesture(tester.getCenter(viewport));
    await finger.moveBy(const Offset(8,0));await tester.pump();
    expect(displayed().vertices[4][0],greaterThan(0));
    expect(tester.widget<IconButton>(undo).onPressed,isNull);
    await finger.cancel();await tester.pumpAndSettle();
    expect(displayed().vertices[4][0],0);
    finger=await tester.startGesture(tester.getCenter(viewport));
    await finger.moveBy(const Offset(8,0));await tester.pump();
    await finger.up();await tester.pumpAndSettle();
    final after=displayed().vertices[4][0];expect(after,greaterThan(0));
    await tester.tap(undo);await tester.pumpAndSettle();
    expect(displayed().vertices[4][0],0);
    await tester.tap(redo);await tester.pumpAndSettle();
    expect(displayed().vertices[4][0],after);
    await tester.tap(find.widgetWithText(FilledButton,'適用'));await tester.pumpAndSettle();
    expect(saved!.vertices[4][0],after);
  });
}
