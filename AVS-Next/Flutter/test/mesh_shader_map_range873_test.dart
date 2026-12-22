import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';

void main(){
  test('Map Range: Blender scalar mapping, reversed ranges, safe zero-width, persistence and ORM bake',(){
    MeshShaderGraph make(int mode,{List<double> defaults=const [1,.25,.75,.25,.75],int last=-1})=>MeshShaderGraph([
      ShaderNode(ShaderKind.rgb),
      ShaderNode(ShaderKind.value),
      ShaderNode(ShaderKind.uvU),
      ShaderNode(ShaderKind.mapRange,value:mode.toDouble(),inputs:[2,-1,-1,-1,last],mapDefaults873:defaults),
    ],[0,1,3,1,1]);
    for(final (mode,lo,inner,hi) in [(0,.25,.375,.75),(1,0.0,.375,1.0),(2,.25,.328125,.75),(3,.25,.3017578125,.75)]){
      final g=MeshShaderGraph.parse(make(mode).toJson());
      expect(g.evaluate(uv:const Offset(0,0)).roughness,lo);
      expect(g.evaluate(uv:const Offset(.375,0)).roughness,closeTo(inner,1e-12));
      expect(g.evaluate(uv:const Offset(1,0)).roughness,hi);
      expect(g.bakeOrm(null,size:4).sample(const Offset(.01,.01))[1],greaterThanOrEqualTo(0));
    }
    expect(make(0,defaults:[1,1,0,1,0]).evaluate(uv:const Offset(.25,0)).roughness,.25);
    expect(make(0,defaults:[1,.5,.5,.2,.8]).evaluate(uv:const Offset(.25,0)).roughness,.2);
    expect(make(0,last:1).evaluate(uv:const Offset(.75,0)).roughness,.5);
    expect(()=>make(0,last:0).evaluate(),throwsFormatException);
    expect(()=>make(4).evaluate(),throwsFormatException);
  });
}
