import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';
void main(){
  test('Blender Math operations, Clamp, zero denominator, variable arity and ORM',(){
    MeshShaderGraph build(int mode,{List<double> defaults=const [.5,.25,.125],bool invalid=false}){
      final count=(mode&15)==4?3:(mode&15)==7?1:2;
      return MeshShaderGraph([
        ShaderNode(ShaderKind.rgb),ShaderNode(ShaderKind.value),ShaderNode(ShaderKind.uvU),
        ShaderNode(ShaderKind.mathOp,value:mode.toDouble(),inputs:[2,invalid?2:-1,-1],mathDefaults874:defaults)
      ],[0,1,count>=1?3:1,1,1]);
    }
    for(final (mode,expected) in [(0,.75),(1,.25),(2,.125),(3,1.0),(4,.25),(5,.25),(6,.5),(7,.5),(8,0.0),(9,1.0)]){
      final g=MeshShaderGraph.parse(build(mode).toJson());
      expect(g.evaluate().roughness,expected);
      expect(g.withLive(true).evaluate().roughness,expected);
    }
    expect(build(3,defaults:[.5,0,0]).evaluate().roughness,0);
    expect(()=>build(7,invalid:true).evaluate(),throwsFormatException);
    final clip=build(16);
    expect(clip.bakeOrm(null,size:4).sample(const Offset(.01,.01))[1],96);
    expect(build(4).connect(3,2,1).evaluate().roughness,.625);
  });
}
