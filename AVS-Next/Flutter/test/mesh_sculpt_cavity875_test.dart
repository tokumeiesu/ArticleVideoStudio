
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mesh_sculpt_test.dart' show sheet;

MeshDocument relief(double z){
  final s=sheet();
  return s.geometry([for(var i=0;i<s.vertices.length;i++)i==4?[0,0,z]:s.vertices[i]],s.faces);
}

void main(){
  test('Signed cavity from oriented local rings, invert and independent blend modes',(){
    final peak=relief(.25),valley=relief(-.25),flat=sheet();
    const blank=[0.0,0.0,0.0,0.0,0.0],start=[.25,.25,.25,.25,.25];
    final crest=sculptCavityMask875(peak,blank,blur:0),trough=sculptCavityMask875(valley,blank,blur:0);
    expect(crest[4],1);expect(trough[4],0);
    final inverted=sculptCavityMask875(peak,blank,blur:0,invert:true);
    for(var i=0;i<crest.length;i++){expect(inverted[i]+crest[i],closeTo(1,1e-10));}
    expect(sculptCavityMask875(flat,start,blur:0),everyElement(.5));
    expect(sculptCavityMask875(flat,start,blur:0,mixFactor:.5),everyElement(.375));
    expect(sculptCavityMask875(flat,start,mode:SculptCavityMix875.add),everyElement(.75));
    expect(sculptCavityMask875(flat,start,mode:SculptCavityMix875.multiply),everyElement(.125));
    expect(sculptCavityMask875(flat,start,mode:SculptCavityMix875.divide),everyElement(.5));
    expect(sculptCavityMask875(flat,start,mode:SculptCavityMix875.subtract),everyElement(0));
    expect(()=>sculptCavityMask875(flat,start,blur:26),throwsFormatException);
    expect(start,everyElement(.25));
    expect(peak.vertices[4], [0,0,.25]);
  });

  testWidgets('Sculpt Mask from Cavity dialog generates a visible mask and one Undo step',
      (tester)async{
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()=>openMeshSculpt(context,sheet(),const MeshView()),child:const Text('Sculpt'))))));
    await tester.tap(find.text('Sculpt'));await tester.pumpAndSettle();
    final viewport=find.byWidgetPredicate((w)=>w is CustomPaint&&w.foregroundPainter.runtimeType.toString()=='_SurfaceBrushOverlay');
    final undo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Undo');
    final redo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Redo');
    await tester.tap(find.text('マスク ▾'));await tester.pumpAndSettle();
    await tester.tap(find.text('くぼみからマスク'));await tester.pumpAndSettle();
    expect(find.text('ぼかし: 2'),findsOneWidget);
    await tester.tap(find.text('マスクを生成'));await tester.pumpAndSettle();
    dynamic painter()=>tester.widget<CustomPaint>(viewport).painter;
    expect(painter().weights,everyElement(.5));
    await tester.tap(undo);await tester.pumpAndSettle();expect(painter(), isA<MeshPainter>());
    await tester.tap(redo);await tester.pumpAndSettle();expect(painter().weights,everyElement(.5));
    final apply=find.widgetWithText(FilledButton,'適用');
    expect(tester.widget<FilledButton>(apply).onPressed,isNull);
  });
}
