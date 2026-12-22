
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MeshDocument quad()=>MeshDocument.initial().edit(rotation:[0,0,0]).geometry(
  [[-1,-1,0],[1,-1,0],[1,1,0],[-1,1,0]],[[0,1,2],[0,2,3]],logicalMapping:[[0,1]]);

void main(){
  test('Sculpt mask filters follow real polygon edges and explicit iterations',(){
    final d=quad();const start=[1.0,0.0,0.0,0.0];
    expect(sculptMaskFilter874(d,start,SculptMaskFilter874.grow,1),[1.0,1.0,0.0,1.0]);
    expect(sculptMaskFilter874(d,start,SculptMaskFilter874.grow,2),[1.0,1.0,1.0,1.0]);
    expect(sculptMaskFilter874(d,start,SculptMaskFilter874.smooth,1),[0.0,.5,0.0,.5]);
    expect(sculptMaskFilter874(d,[0.0,1.0,1.0,1.0],SculptMaskFilter874.shrink,1),[0.0,0.0,1.0,0.0]);
    final sharp=sculptMaskFilter874(d,[.8,.6,.4,.2],SculptMaskFilter874.sharpen,1);
    expect(sharp, pairwiseCompare<double,double>([.65,.65,.35,.35],(actual,wanted)=>(actual-wanted).abs()<1e-10,'Sharpen formula'));
    expect(start,[1.0,0.0,0.0,0.0]);
    expect(()=>sculptMaskFilter874(d,start,SculptMaskFilter874.grow,101),throwsFormatException);
  });
  testWidgets('Sculpt Mask menu filter runs as one undoable operation without changing geometry',
      (tester)async{
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()=>openMeshSculpt(context,quad(),const MeshView()),child:const Text('Sculpt'))))));
    await tester.tap(find.text('Sculpt'));await tester.pumpAndSettle();
    final viewport=find.byWidgetPredicate((w)=>w is CustomPaint&&w.foregroundPainter.runtimeType.toString()=='_SurfaceBrushOverlay');
    List<double> weights(){
      final p=tester.widget<CustomPaint>(viewport).painter as dynamic;
      return p.weights as List<double>;
    }
    final undo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Undo');
    final redo=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='Redo');
    await tester.tap(find.text('マスクを塗る'));await tester.pumpAndSettle();
    final box=tester.getRect(viewport);
    final edge=92*(box.width/960<box.height/540?box.width/960:box.height/540);
    await tester.tapAt(box.center+Offset(-edge+.8,edge-.8));await tester.pumpAndSettle();
    final before=weights();
    expect(before.where((v)=>v>0).length,1);
    await tester.tap(find.text('マスク ▾'));await tester.pumpAndSettle();
    await tester.tap(find.text('マスクを拡張'));await tester.pumpAndSettle();
    expect(find.text('反復回数: 1'),findsOneWidget);
    await tester.tap(find.text('フィルターを適用'));await tester.pumpAndSettle();
    final after=weights();
    expect(after.where((v)=>v>0).length,3);
    await tester.tap(undo);await tester.pumpAndSettle();expect(weights(),before);
    await tester.tap(redo);await tester.pumpAndSettle();expect(weights(),after);
    final apply=find.widgetWithText(FilledButton,'適用');
    expect(tester.widget<FilledButton>(apply).onPressed,isNull);
  });
}
