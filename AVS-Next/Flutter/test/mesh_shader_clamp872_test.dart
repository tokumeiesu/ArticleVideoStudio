import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';

void main(){
  test('Clamp keeps Blender Min Max and Range distinct when limits cross',(){
    final graph=MeshShaderGraph([
      ShaderNode(ShaderKind.rgb),
      ShaderNode(ShaderKind.value),
      ShaderNode(ShaderKind.uvU),
      ShaderNode(ShaderKind.clamp,value:0,inputs:[2,-1,-1],clampDefaults872:[1,.75,.25]),
    ],[0,1,3,1,1]);
    expect(graph.evaluate(uv:const Offset(.5,.5)).roughness,.25);
    final range=graph.replace(3,graph.nodes[3].edit(value:1));
    final saved=MeshShaderGraph.parse(range.toJson());
    for(final (u,value) in [(0.0,.25),(.5,.5),(1.0,.75)]){
      expect(saved.evaluate(uv:Offset(u,0)).roughness,value);
      expect(saved.withLive(true).evaluate(uv:Offset(u,0)).roughness,value);
    }
    final pixels=saved.bakeOrm(null,size:8).copyRgba();
    expect(pixels[1],64);
    expect(pixels[29],191);
    expect(saved.connect(3,0,-1).evaluate().roughness,.75);
    expect(()=>saved.connect(3,0,0),throwsFormatException);
    final invalid=saved.toJson();
    invalid['nodes'][3]['clamp_defaults872']=[1,2,0];
    expect(()=>MeshShaderGraph.parse(invalid),throwsFormatException);
  });
}
