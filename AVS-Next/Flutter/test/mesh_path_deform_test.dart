import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  test('straight path identity and transverse scale on each axis',(){
    final base=MeshDocument.initial();
    for(var axis=0;axis<3;axis++){
      final path=[for(final s in [-1.0,1.0])List<double>.generate(3,(a)=>a==axis?s:0)];
      final m=MeshModifier('curve_path',axis:axis,offset:1,count:1,path:path);
      final d=base.withModifiers([m]);expect(d.evaluated.vertices,base.vertices);expect(d.evaluated.faces,base.faces);
      expect(d.withModifiers([m.edit(enabled:false)]).evaluated.toJson(),base.toJson());
      final e=d.withModifiers([m.edit(offset:.5)]).evaluated;for(var i=0;i<e.vertices.length;i++)for(var a=0;a<3;a++)expect(e.vertices[i][a],closeTo(base.vertices[i][a]*(a==axis?1:.5),1e-10));
    }
  });
  test('array then open curve snapshot, bake, restore, reject invalid path',(){
    final base=MeshDocument.initial();
    final array=MeshModifier('array',offset:2.5,count:2);
    final s=MeshCurveSpec.initial(0).edit({'controls':[[-2,0,0],[-1,.5,0],[1,-.5,0],[2,0,0]],'resolution':16});
    final m=MeshModifier('curve_path',offset:.25,count:1,path:MeshPathDeform.fromSpline(s));
    final a=base.withModifiers([array]).evaluated,d=base.withModifiers([array,m]);
    expect(d.vertices,base.vertices);expect(d.evaluated.faces,a.faces);expect(d.evaluated.uv,a.uv);expect(d.evaluated.faceSlots,a.faceSlots);expect(d.evaluated.vertices,isNot(a.vertices));
    expect(d.applyFirstModifier().applyFirstModifier().toJson(),d.evaluated.toJson());
    expect(MeshDocument.parse(jsonDecode(jsonEncode(d.toJson()))).evaluated.toJson(),d.evaluated.toJson());
    expect(()=>base.withModifiers([m.edit(path:[[0,0,0],[0,0,0]])]),throwsFormatException);
    expect(()=>base.withModifiers([m.edit(path:[[0,0,0],[1,0,0],[0,0,0]])]),throwsFormatException);
    expect(()=>base.withModifiers([MeshModifier('array',path:m.path)]),throwsFormatException);
    expect(()=>base.withModifiers([const MeshModifier('curve_path',offset:1,count:1,enabled:false)]),throwsFormatException);
  });
  test('path deformation preserves UV, logical partition, and mesh weights',(){
    final base=MeshCurveTube.generate(MeshDocument.initial(),[[-1,0,0],[-.3,0,0],[.3,0,0],[1,0,0]],resolution:8,sides:6,radius:.1).withWeights(const MeshWeights(vertexCrease:{0:.5}));
    final path=MeshCurveTube.sample([[-1,0,0],[-.3,.2,0],[.3,.2,.2],[1,0,.2]],'bezier',16,[1,1,1,1]);
    final d=base.withModifiers([MeshModifier('curve_path',count:1,offset:1,path:path)]).evaluated;
    expect(d.faces,base.faces);expect(d.uv,base.uv);expect(d.logicalFaces,base.logicalFaces);expect(d.weights.toJson(),base.weights.toJson());expect(d.vertices,isNot(base.vertices));
  });
}
