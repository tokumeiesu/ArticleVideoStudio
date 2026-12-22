import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';
MeshShaderGraph graph()=>MeshShaderGraph([
  ShaderNode(ShaderKind.rgb,rgb:[255,0,0]),
  ShaderNode(ShaderKind.value,x:220),
  ShaderNode(ShaderKind.uvU,x:30,y:220),
  ShaderNode(ShaderKind.brightContrast,x:320,y:125,inputs:[0,2,-1]),
  ShaderNode(ShaderKind.gamma,x:550,y:125,inputs:[3,-1]),
],[4,1,1,1,1]);
void main(){
  test('Blender tone nodes preserve linked/default values, parse and linear bake',(){
    final a=MeshShaderGraph.parse(graph().toJson());
    expect(a.evaluate(uv:const Offset(.5,0)).rgb,[255,188,188]);
    final changed=a.replace(4,a.nodes[4].edit(tone876:[2]));
    expect(changed.evaluate(uv:const Offset(.5,0)).rgb,[255,137,137]);
    expect(changed.bakeBaseColor(size:5).sample(const Offset(.5,.5)),[255,137,137]);
    expect(()=>a.replace(4,a.nodes[4].edit(tone876:[0])).evaluate(),throwsFormatException);
  });
  testWidgets('Standard material editor adjusts Gamma and applies texture bake',(tester)async{
    MeshShaderGraph? result;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(ctx)=>Scaffold(body:TextButton(
      onPressed:()async=>result=await showMeshShaderGraph(ctx,graph(),graph().evaluate()),
      child:const Text('OPEN'))))));
    await tester.tap(find.text('OPEN'));await tester.pumpAndSettle();
    expect(find.textContaining('明るさ・コントラスト'),findsOneWidget);
    expect(find.textContaining('ガンマ (Gamma)'),findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('tone876-4-1')),'2');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('適用方式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('画像ベイクして適用'));await tester.pumpAndSettle();
    expect(result?.nodes[4].tone876,[2.0]);
    expect(result?.bakeBaseColor(size:5).sample(const Offset(.5,.5)),[255,137,137]);
    expect(tester.takeException(),isNull);
  });
}
