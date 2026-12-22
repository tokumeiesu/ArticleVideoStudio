
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MeshDocument strip877()=>MeshDocument.initial().edit(rotation:[0,0,0]).geometry(
  [[-1,-1,0],[0,-1,0],[1,-1,0],[-1,1,0],[0,1,0],[1,1,0]],
  [[0,1,4],[0,4,3],[1,2,5],[1,5,4]],logicalMapping:[[0,1],[2,3]]);

void main(){
  test('Face sets apply per polygon and protect the true internal border',(){
    final d=strip877();
    const initial=[1,1,1,1],old=[1.0,0.0,0.0,0.0,0.0,0.0];
    expect(sculptFaceSetsFromMask877(d,initial,[.5,0,0,0,0,0]),initial);
    final sets=sculptFaceSetsFromMask877(d,initial,old);
    expect(sets,[2,2,1,1]);
    expect(sculptBoundaryMask876(d,List.filled(6,0.0),faceSets:sets),[0,1,0,0,1,0]);
    expect(sculptBoundaryMask876(d,List.filled(6,0.0),steps:2,faceSets:sets),[.25,1,.25,.25,1,.25]);
    expect(old,[1,0,0,0,0,0]);
    const view=MeshView(),size=Size(960,540);
    final isolated=MeshSculpt(d,visibleFaces877:{0,1});
    expect(isolated.faceAt877(view,size,const Offset(510,270)),isNull);
    expect(isolated.faceAt877(view,size,const Offset(450,270)),isNotNull);
    expect(isolated.stroke(view,size,[(const Offset(570,360),1.0)],mode:MeshSculptMode.draw),same(d));
  });
  testWidgets('Face Sets workflow: from mask, isolate, show all, then mask the internal border',
      (tester)async{
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()=>openMeshSculpt(context,strip877(),const MeshView()),child:const Text('Sculpt'))))));
    await tester.tap(find.text('Sculpt'));await tester.pumpAndSettle();
    final viewport=find.byWidgetPredicate((w)=>w is CustomPaint&&w.foregroundPainter.runtimeType.toString()=='_SurfaceBrushOverlay');
    final undo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Undo');
    Future<void> menu(String menu,String action)async{
      await tester.tap(find.text(menu));await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(action));await tester.tap(find.text(action));await tester.pumpAndSettle();
    }
    await tester.tap(find.text('マスクを塗る'));await tester.pumpAndSettle();
    final box=tester.getRect(viewport);
    final edge=92*(box.width/960<box.height/540?box.width/960:box.height/540);
    for(var i=0;i<3;i++){await tester.tapAt(box.center+Offset(-edge+.8,edge-.8));await tester.pumpAndSettle();}
    await menu('面セット ▾','マスクから面セットを作成');
    dynamic painter()=>tester.widget<CustomPaint>(viewport).painter;
    expect(painter().faceSets877,[2,2,1,1]);
    await menu('面セット ▾','面セットを分離');
    await tester.tapAt(box.center+Offset(-edge*.5,0));await tester.pumpAndSettle();
    expect(painter().isolated877,2);
    await menu('面セット ▾','すべて表示');expect(painter().isolated877,isNull);
    await menu('マスク ▾','面セット境界からマスク');
    await tester.tap(find.text('マスクを生成'));await tester.pumpAndSettle();
    expect(painter().weights,[0,1,0,0,1,0]);
    await tester.tap(undo);await tester.pumpAndSettle();
    expect(painter().weights[0],greaterThan(.5));
  });
}
