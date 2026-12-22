
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MeshDocument row878()=>MeshDocument.initial().edit(rotation:[0,0,0]).addMaterial().geometry(
  [[-1.5,-1,0],[-.5,-1,0],[.5,-1,0],[1.5,-1,0],[-1.5,1,0],[-.5,1,0],[.5,1,0],[1.5,1,0]],
  [[0,1,5],[0,5,4],[1,2,6],[1,6,5],[2,3,7],[2,7,6]],
  logicalMapping:[[0,1],[2,3],[4,5]],assignments:[1,1,0,0,0,0]);

void main(){
  test('Initialize Face Sets by material or shared-edge parts; grow and shrink one polygon ring',(){
    final d=row878();
    const blank=[1,1,1,1,1,1],start=[2,2,1,1,1,1],grown=[2,2,2,2,1,1];
    expect(sculptInitializeFaceSets878(d,blank,materials:true),start);
    expect(sculptInitializeFaceSets878(d,start,materials:false),blank);
    expect(sculptResizeFaceSet878(d,start,2,grow:true),grown);
    expect(sculptResizeFaceSet878(d,grown,2,grow:false),start);
    expect(sculptResizeFaceSet878(d,start,2,grow:true,visibleFaces:{0,1}),start);
    final disconnected=d.geometry(
      [[-1,-1,0],[0,-1,0],[0,0,0],[1,0,0],[1,1,0]],
      [[0,1,2],[2,3,4]],assignments:[1,0]);
    expect(sculptInitializeFaceSets878(disconnected,[1,1],materials:false),[1,2]);
    expect(sculptResizeFaceSet878(disconnected,[1,2],2,grow:true),[2,2]);
    expect(start,[2,2,1,1,1,1]);
  });
  testWidgets('Face Sets menu initializes, grows, shrinks, and undoes as one transaction',
      (tester)async{
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()=>openMeshSculpt(context,row878(),const MeshView()),child:const Text('Sculpt'))))));
    await tester.tap(find.text('Sculpt'));await tester.pumpAndSettle();
    final viewport=find.byWidgetPredicate((w)=>w is CustomPaint&&w.foregroundPainter.runtimeType.toString()=='_SurfaceBrushOverlay');
    final undo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Undo');
    Future<void> menu(String action)async{
      await tester.tap(find.text('面セット ▾'));await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(action));await tester.tap(find.text(action));await tester.pumpAndSettle();
    }
    await menu('面セットを初期化…');
    await tester.tap(find.text('マテリアルごと'));await tester.pumpAndSettle();
    dynamic painter()=>tester.widget<CustomPaint>(viewport).painter;
    expect(painter().faceSets877,[2,2,1,1,1,1]);
    final box=tester.getRect(viewport);
    final edge=92*(box.width/960<box.height/540?box.width/960:box.height/540);
    await menu('面セットの範囲を広げる');
    await tester.tapAt(box.center+Offset(-edge,0));await tester.pumpAndSettle();
    expect(painter().faceSets877,[2,2,2,2,1,1]);
    await menu('面セットの範囲を狭める');
    await tester.tapAt(box.center+Offset(-edge,0));await tester.pumpAndSettle();
    expect(painter().faceSets877,[2,2,1,1,1,1]);
    await tester.tap(undo);await tester.pumpAndSettle();
    expect(painter().faceSets877,[2,2,2,2,1,1]);
    final apply=find.widgetWithText(FilledButton,'適用');
    expect(tester.widget<FilledButton>(apply).onPressed,isNull);
  });
}
