import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';

MeshShaderGraph graph879({bool connected=true})=>MeshShaderGraph([
  ShaderNode(ShaderKind.value,x:225),
  ShaderNode(ShaderKind.uvU,x:25,y:225),
  ShaderNode(ShaderKind.combineColorRgb,x:115,y:80,inputs:[-1,1,-1],channels877:[.25,0,1]),
  ShaderNode(ShaderKind.separateColorRgb,x:345,y:80,inputs:[2]),
  ShaderNode(ShaderKind.combineColorRgb,x:580,y:80,inputs:connected?[131,67,99]:[-1,-1,-1]),
],[4,0,0,0,0]);
void main(){
  test('Separate is three independently typed ports; save/bake/reindex and optical outputs',(){
    final g=MeshShaderGraph.parse(graph879().toJson());
    expect(g.evaluate(uv:const Offset(.5,0)).rgb,[255,137,188]);
    expect(g.bakeBaseColor(size:5).sample(const Offset(.5,.5)),[255,137,188]);
    final optical=MeshShaderGraph(g.nodes,[4,99,67,0,131],live:true);
    expect(optical.evaluate(uv:const Offset(.5,0)).metallic,.5);
    expect(optical.evaluate(uv:const Offset(.5,0)).roughness,.25);
    expect(optical.evaluate(uv:const Offset(.5,0)).opacity,1);
    expect(MeshShaderGraph.parse(optical.toJson()).version,6);
    expect(g.remove(1).nodes[3].inputs,[130,66,98]);
    expect(g.remove(3).nodes[3].inputs,[-1,-1,-1]);
    expect(()=>g.connect(4,0,3),throwsFormatException);
    expect(()=>g.connect(4,0,130),throwsFormatException);
    expect(()=>g.connect(3,0,4),throwsFormatException);
  });
  testWidgets('Actual shader dialog connects Blue to Red and Green to Blue then bakes',(tester)async{
    final initial=graph879(connected:false);
    MeshShaderGraph? result;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(ctx)=>Scaffold(body:TextButton(
       onPressed:() async=>result=await showMeshShaderGraph(ctx,initial,initial.evaluate()),
       child:const Text('OPEN'))))));
    await tester.tap(find.text('OPEN'));await tester.pumpAndSettle();
    expect(find.textContaining('カラー分離 (RGB)'),findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('split879-3-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('赤 (R)  未接続').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('split879-3-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('青 (B)  未接続').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('適用方式'));await tester.pumpAndSettle();
    await tester.tap(find.text('画像ベイクして適用'));await tester.pumpAndSettle();
    expect(result?.nodes[4].inputs,[131,-1,99]);
    expect(result?.bakeBaseColor(size:5).sample(const Offset(.5,.5)),[255,0,188]);
    expect(tester.takeException(),isNull);
  });
}
