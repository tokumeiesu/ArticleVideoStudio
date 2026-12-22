import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';

MeshShaderGraph graph878([int mode=0])=>MeshShaderGraph([
  ShaderNode(ShaderKind.value,x:225),
  ShaderNode(ShaderKind.uvU,x:30,y:225),
  ShaderNode(ShaderKind.combineColorRgb,x:400,y:110,inputs:[1,-1,-1],channels877:[0,1,.25],combineMode878:mode)
],[2,0,0,0,0]);
void main(){
  test('Combine Color RGB legacy, HSV and HSL save, wrap and bake',(){
    final rgb=graph878();final hsv=MeshShaderGraph.parse(graph878(1).toJson());final hsl=MeshShaderGraph.parse(graph878(2).toJson());
    expect(rgb.toJson()['nodes'].last.containsKey('combine_mode878'),isFalse);
    expect(MeshShaderGraph.parse(rgb.toJson()).evaluate(uv:const Offset(.5,0)).rgb,[188,255,137]);
    expect(hsv.evaluate(uv:const Offset(.5,0)).rgb,[0,137,137]);
    expect(hsl.bakeBaseColor(size:5).sample(const Offset(.5,.5)),[0,188,188]);
    expect(hsv.evaluate(uv:const Offset(1,0)).rgb,[137,0,0]);
    expect(hsl.evaluate(uv:const Offset(1,0)).rgb,[188,0,0]);
    expect(()=>graph878(3).evaluate(),throwsFormatException);
  });
  testWidgets('Actual material dialog preserves hue link while showing HSL sockets and bakes output',(tester)async{
    final initial=graph878();
    MeshShaderGraph? result;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(ctx)=>Scaffold(body:TextButton(
      onPressed:()async=>result=await showMeshShaderGraph(ctx,initial,initial.evaluate()),
      child:const Text('OPEN'))))));
    await tester.tap(find.text('OPEN'));await tester.pumpAndSettle();
    expect(find.textContaining('赤 (R)'),findsOneWidget);
    final mode=find.byKey(const ValueKey('colorMode878-2'));
    await tester.tap(mode);await tester.pumpAndSettle();
    await tester.tap(find.text('HSV').last);await tester.pumpAndSettle();
    expect(find.textContaining('色相 (H)'),findsOneWidget);
    expect(find.textContaining('明度 (V)'),findsWidgets);
    await tester.tap(mode);await tester.pumpAndSettle();
    await tester.tap(find.text('HSL').last);await tester.pumpAndSettle();
    expect(find.textContaining('輝度 (L)'),findsWidgets);
    await tester.tap(find.byTooltip('適用方式'));await tester.pumpAndSettle();
    await tester.tap(find.text('画像ベイクして適用'));await tester.pumpAndSettle();
    expect(result?.nodes[2].combineMode878,2);
    expect(result?.nodes[2].inputs,[1,-1,-1]);
    expect(result?.bakeBaseColor(size:5).sample(const Offset(.5,.5)),[0,188,188]);
    expect(tester.takeException(),isNull);
  });
}
