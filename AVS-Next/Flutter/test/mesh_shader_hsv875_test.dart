import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_shader_graph.dart';

void main(){
  test('HSV matches Blender neutral, rotations, saturation, value, factor and persisted texture bake',(){
    MeshShaderGraph build(List<double> d,{bool uv=false,int color=0})=>MeshShaderGraph([
      ShaderNode(ShaderKind.rgb,rgb:[255,0,0]),
      ShaderNode(ShaderKind.value,value:.5),
      ShaderNode(ShaderKind.uvU),
      ShaderNode(ShaderKind.hueSaturationValue,rgb:[255,0,0],inputs:[uv?2:-1,-1,-1,-1,color],hsvDefaults875:d)
    ],[3,1,1,1,1]);
    expect(build([.5,1,1,1]).evaluate().rgb,[255,0,0]);
    expect(build([5/6,1,1,1]).evaluate().rgb,[0,255,0]);
    expect(build([1/6,1,1,1]).evaluate().rgb,[0,0,255]);
    expect(build([.5,0,.5,1]).evaluate().rgb,[188,188,188]);
    expect(build([1,1,1,0]).evaluate().rgb,[255,0,0]);
    final a=MeshShaderGraph.parse(build([.5,1,1,1],uv:true,color:-1).toJson());
    expect(a.evaluate(uv:const Offset(0,0)).rgb,[0,255,255]);
    expect(a.withLive(true).evaluate(uv:const Offset(.5,0)).rgb,[255,0,0]);
    final baked=a.bakeBaseColor(size:5);
    expect(baked.sample(const Offset(.5,.5)),[255,0,0]);
    expect(baked.sample(const Offset(.1,.5)),isNot([255,0,0]));
    expect(()=>build([.5,1,1,1],color:1).evaluate(),throwsFormatException);
  });
}
