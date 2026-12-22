import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';

MeshShaderGraph graph880({int split=0,int combined=0})=>MeshShaderGraph([
  ShaderNode(ShaderKind.value,x:225),
  ShaderNode(ShaderKind.uvU,x:25,y:225),
  ShaderNode(ShaderKind.combineColorRgb,x:115,y:80,inputs:[-1,1,-1],channels877:[.25,0,1]),
  ShaderNode(ShaderKind.separateColorRgb,x:345,y:80,inputs:[2],combineMode878:split),
  ShaderNode(ShaderKind.combineColorRgb,x:580,y:80,inputs:[67,99,131],combineMode878:combined),
],[4,0,0,0,0]);

void main(){
  test('Independent ports, legacy RGB, HSV/HSL roundtrip and achromatic safeguards',(){
    final rgb=graph880().evaluate(uv:const Offset(.5,0)).rgb;
    expect(rgb,[137,188,255]);
    for(final mode in [1,2]){
      final src=graph880(split:mode,combined:mode);
      final restored=MeshShaderGraph.parse(src.toJson());
      expect(restored.nodes[3].combineMode878,mode);
      expect(restored.bakeBaseColor(size:5).sample(const Offset(.5,.5)),rgb);
      final achromatic=MeshShaderGraph([
        ShaderNode(ShaderKind.separateColorRgb,rgb:[128,128,128],combineMode878:mode),
        ShaderNode(ShaderKind.combineColorRgb,inputs:[64,96,128]),
        ShaderNode(ShaderKind.value),
      ],[1,2,2,2,2]);
      expect(achromatic.evaluate().rgb,[0,0,128]);
    }
    expect(()=>graph880(split:3).evaluate(),throwsFormatException);
  });
  testWidgets('Material editor switches RGB→HSV→HSL, preserves wires and bakes values',(tester)async{
    final initial=graph880();
    MeshShaderGraph? result;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(ctx)=>Scaffold(body:TextButton(
      onPressed:() async=>result=await showMeshShaderGraph(ctx,initial,initial.evaluate()),
      child:const Text('OPEN'))))));
    await tester.tap(find.text('OPEN'));await tester.pumpAndSettle();
    expect(find.textContaining('カラー分離 (RGB)'),findsOneWidget);
    final selector=find.byKey(const ValueKey('colorMode878-3'));
    await tester.tap(selector);await tester.pumpAndSettle();
    await tester.tap(find.text('HSV').last);await tester.pumpAndSettle();
    expect(find.textContaining('カラー分離 (HSV)'),findsOneWidget);
    expect(find.text('色相 (H)'),findsOneWidget);
    expect(find.textContaining('#4/V'),findsOneWidget);
    await tester.tap(selector);await tester.pumpAndSettle();
    await tester.tap(find.text('HSL').last);await tester.pumpAndSettle();
    expect(find.text('輝度 (L)'),findsOneWidget);
    expect(find.textContaining('#4/L'),findsOneWidget);
    await tester.tap(find.byTooltip('適用方式'));await tester.pumpAndSettle();
    await tester.tap(find.text('画像ベイクして適用'));await tester.pumpAndSettle();
    expect(result?.nodes[3].combineMode878,2);
    expect(result?.nodes[4].inputs,[67,99,131]);
    expect(result?.bakeBaseColor(size:5).sample(const Offset(.5,.5)),[MeshShaderGraph.srgb(11/18),255,MeshShaderGraph.srgb(.625)]);
    expect(tester.takeException(),isNull);
  });
}
