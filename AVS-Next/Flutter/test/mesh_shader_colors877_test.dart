import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';
MeshShaderGraph graph877()=>MeshShaderGraph([
  ShaderNode(ShaderKind.rgb,rgb:[0,255,0]),
  ShaderNode(ShaderKind.value,x:220),
  ShaderNode(ShaderKind.uvU,x:30,y:220),
  ShaderNode(ShaderKind.rgbToBw,x:320,y:125,inputs:[0]),
  ShaderNode(ShaderKind.combineColorRgb,x:550,y:125,inputs:[2,3,-1],channels877:[0,.1,.25]),
],[4,1,1,1,1]);
void main(){
  test('Blender RGB luma, linear combine, save and texture bake',(){
    final a=MeshShaderGraph.parse(graph877().toJson());
    expect(a.evaluate(uv:const Offset(.5,0)).rgb,[188,220,137]);
    expect(a.bakeBaseColor(size:5).sample(const Offset(.5,.5)),[188,220,137]);
    final edited=a.replace(0,a.nodes[0].edit(rgb:[255,0,0]));
    expect(edited.evaluate(uv:const Offset(.5,0)).rgb,[188,127,137]);
    expect(()=>a.replace(4,a.nodes[4].edit(channels877:[1.1,0,0])).evaluate(),throwsFormatException);
  });
  testWidgets('Edit blue in Combine Color and apply texture bake',(tester)async{
    MeshShaderGraph? result;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(ctx)=>Scaffold(body:TextButton(
      onPressed:()async=>result=await showMeshShaderGraph(ctx,graph877(),graph877().evaluate()),
      child:const Text('OPEN'))))));
    await tester.tap(find.text('OPEN'));await tester.pumpAndSettle();
    expect(find.textContaining('RGB → 白黒'),findsOneWidget);
    expect(find.textContaining('カラー合成'),findsOneWidget);
    final slider=find.byKey(const ValueKey('combine877-4-2'));
    expect(slider,findsOneWidget);
    final r=tester.getRect(slider);
    await tester.tapAt(Offset(r.right-1,r.center.dy));await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('適用方式'));await tester.pumpAndSettle();
    await tester.tap(find.text('画像ベイクして適用'));await tester.pumpAndSettle();
    expect(result?.nodes[4].channels877[2],1.0);
    expect(result?.bakeBaseColor(size:5).sample(const Offset(.5,.5)),[188,220,255]);
    expect(tester.takeException(),isNull);
  });
}
