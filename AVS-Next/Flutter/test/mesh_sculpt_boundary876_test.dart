
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MeshDocument grid876({bool hole=false}){
  final side=hole?7:5,fs=<List<int>>[], logical=<List<int>>[];
  for(var y=0;y<side-1;y++){for(var x=0;x<side-1;x++){
    if(hole&&x==2&&y==2)continue;
    final a=x+y*side;
    logical.add([fs.length,fs.length+1]);
    fs.addAll([[a,a+1,a+side+1],[a,a+side+1,a+side]]);
  }}
  return MeshDocument.initial().edit(rotation:[0,0,0]).geometry(
    [for(var y=0;y<side;y++)for(var x=0;x<side;x++)[(x-side~/2)*.4,(y-side~/2)*.4,0.0]],
    fs,logicalMapping:logical);
}

void main(){
  test('Boundary mask follows legitimate mesh edges, not triangulation shortcuts',(){
    final d=grid876(),old=List<double>.filled(25,0);
    final first=sculptBoundaryMask876(d,old);
    expect(first[0],1);expect(first[24],1);expect(first[6],0);expect(first[12],0);
    final step2=sculptBoundaryMask876(d,old,steps:2);
    expect(step2[6],.25);expect(step2[12],0);
    final step4=sculptBoundaryMask876(d,old,steps:4);
    expect(step4[6],.5625);expect(step4[12],.25);
    final f=grid876(hole:true);
    final rim=sculptBoundaryMask876(f,List.filled(49,0.0));
    expect(rim[2+2*7],1);expect(rim[3+3*7],1);expect(rim[4+4*7],0);
    final closed=MeshDocument.initial();
    expect(sculptBoundaryMask876(closed,List.filled(closed.vertices.length,0.0)),everyElement(0));
    final mixed=sculptBoundaryMask876(d,List.filled(25,.25),mixFactor:.5,mode:SculptCavityMix875.add);
    expect(mixed[0],.625);expect(mixed[12],.25);
    expect(old,everyElement(0));
    expect(()=>sculptBoundaryMask876(d,old,steps:21),throwsFormatException);
  });

  testWidgets('Mask from Mesh Boundary creates rim protection with one Undo', (tester)async{
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()=>openMeshSculpt(context,grid876(),const MeshView()),child:const Text('Sculpt'))))));
    await tester.tap(find.text('Sculpt'));await tester.pumpAndSettle();
    final viewport=find.byWidgetPredicate((w)=>w is CustomPaint&&w.foregroundPainter.runtimeType.toString()=='_SurfaceBrushOverlay');
    final undo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Undo');
    final redo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Redo');
    await tester.tap(find.text('マスク ▾'));await tester.pumpAndSettle();
    await tester.tap(find.text('メッシュ境界からマスク'));await tester.pumpAndSettle();
    expect(find.text('伝播ステップ: 1'),findsOneWidget);
    await tester.tap(find.text('マスクを生成'));await tester.pumpAndSettle();
    dynamic painter()=>tester.widget<CustomPaint>(viewport).painter;
    expect(painter().weights.where((double v)=>v==1).length,16);
    expect(painter().weights[12],0);
    await tester.tap(undo);await tester.pumpAndSettle();expect(painter(),isA<MeshPainter>());
    await tester.tap(redo);await tester.pumpAndSettle();expect(painter().weights[0],1);
    // Interior brush remains editable without disturbing the protected rim.
    await tester.tapAt(tester.getCenter(viewport));await tester.pumpAndSettle();
    final apply=find.widgetWithText(FilledButton,'適用');
    expect(tester.widget<FilledButton>(apply).onPressed,isNotNull);
  });
}
