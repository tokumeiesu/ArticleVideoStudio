
import 'dart:convert';
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MeshDocument asymmetric(){
  final src=MeshDocument.initial().addMaterial();
  return src.geometry([
    for(final p in src.vertices)[for(var a=0;a<3;a++)p[a]*(p[a]>0?1.4:.75)]
  ],src.faces,assignments:List.generate(src.faces.length,(i)=>i%2),
    uvMapping:[for(var i=0;i<src.faces.length;i++)...const [Offset(0,0),Offset(1,0),Offset(0,1)]]);
}
void main(){
  test('Symmetrize clips and reflects each local axis, welds the seam and keeps face UV and material',(){
    final src=asymmetric(),before=jsonEncode(src.toJson());
    for(var axis=0;axis<3;axis++){
      for(final side in [-1,1]){
        final result=MeshSculptSymmetrize872.apply(src,axis,side,.0001);
        final limit=side < 0 ? .75 : 1.4;
        expect(result.vertices.map((v)=>v[axis]).reduce((x,y)=>x>y?x:y),closeTo(limit,1e-9));
        expect(result.vertices.map((v)=>v[axis]).reduce((x,y)=>x<y?x:y),closeTo(-limit,1e-9));
        final counts=<(int,int),int>{};
        for(final tri in result.faces){
          for(var j=0;j<3;j++){
            final a=tri[j],b=tri[(j+1)%3],k=a<b?(a,b):(b,a);counts.update(k,(v)=>v+1,ifAbsent:()=>1);
          }
        }
        expect(counts.values.every((v)=>v==2),isTrue);
        expect(result.vertices.length,result.vertices.map((v)=>v.join(',')).toSet().length);
        expect(result.uv!.length,result.faces.length*3);
        expect(List.generate(result.faces.length,result.slotAt).toSet(),{0,1});
        expect(jsonEncode(MeshDocument.parse(result.toJson()).toJson()),jsonEncode(result.toJson()));
      }
    }
    expect(jsonEncode(src.toJson()),before);
    expect(()=>MeshSculptSymmetrize872.apply(src,3,1,.0001),throwsFormatException);
  });
  testWidgets('Sculpt Symmetry panel applies, undoes, redoes, and commits the topology', (tester)async{
    final src=asymmetric();
    MeshDocument? saved;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()async{saved=await openMeshSculpt(context,src,const MeshView());},
      child:const Text('Sculpt'))))));
    await tester.tap(find.text('Sculpt'));await tester.pumpAndSettle();
    await tester.tap(find.text('対称 / Symmetry'));await tester.pumpAndSettle();
    await tester.tap(find.text('対称化 / Symmetrize'));await tester.pumpAndSettle();
    final undo=find.byWidgetPredicate((w)=>w is IconButton && w.tooltip=='Undo'),redo=find.byWidgetPredicate((w)=>w is IconButton && w.tooltip=='Redo');
    expect(tester.widget<IconButton>(undo).onPressed,isNotNull);
    await tester.tap(undo);await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(redo).onPressed,isNotNull);
    await tester.tap(redo);await tester.pumpAndSettle();
    await tester.tap(find.text('適用'));await tester.pumpAndSettle();
    expect(saved,isNotNull);
    expect(saved!.faces.length,greaterThan(src.faces.length));
  });
}
