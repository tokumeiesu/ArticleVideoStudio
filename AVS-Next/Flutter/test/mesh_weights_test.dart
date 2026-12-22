import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  const mod=MeshModifier('catmull_clark',offset:0,count:2);
  test('individual creases, selected attribute matching, persistence and split provenance',(){
    final d=MeshDocument.initial().logicalTopology.freeze();
    int edge(int a,int b)=>d.edges.indexWhere((e)=>e[0]==a&&e[1]==b);
    var w=d.weights.edit(d,{edge(0,1),edge(0,3),edge(0,4)},1,edge:true,bevel:false);
    w=w.edit(d,{1},1,edge:false,bevel:false).edit(d,{edge(0,1)},.5,edge:true,bevel:true).edit(d,{2},.25,edge:false,bevel:true);
    final base=d.withWeights(w);expect(base.weights.similar(base,edge(0,1),edge:true,bevel:false).length,3);
    final saved=base.withModifiers([mod]);final evaluated=saved.evaluated;
    expect(evaluated.vertices[0],d.vertices[0]);expect(evaluated.vertices[1],d.vertices[1]);expect(evaluated.weights.edgeCrease.length,12);expect(evaluated.weights.edgeBevel.length,4);expect(evaluated.weights.vertexBevel,{2:.25});
    expect(MeshDocument.parse(jsonDecode(jsonEncode(saved.toJson()))).evaluated.toJson(),evaluated.toJson());
    expect(saved.applyFirstModifier().toJson(),evaluated.toJson());
    expect(()=>base.weights.edit(base,{edge(0,2)},1,edge:true,bevel:false),throwsFormatException);
    expect(()=>base.logicalTopology.autoGroups(),throwsFormatException);
    expect(()=>base.withModifiers([const MeshModifier('mirror')]),throwsFormatException);
    expect(base.withWeights(const MeshWeights()).weights.isEmpty,isTrue);
  });
  test('fractional edge weight changes edge point; malformed sparse attributes rejected',(){
    final d=MeshDocument.initial().logicalTopology.freeze();final edge=d.edges.indexWhere((e)=>e[0]==0&&e[1]==1);
    final soft=d.withModifiers([mod.edit(count:1)]).evaluated;
    final weighted=d.withWeights(d.weights.edit(d,{edge},.5,edge:true,bevel:false));final out=weighted.withModifiers([mod.edit(count:1)]).evaluated;
    // (0,1) sorts first among logical edges; new edge vertex index is 8.
    for(var i=0;i<3;i++){expect(out.vertices[8][i],closeTo((soft.vertices[8][i]+(d.vertices[0][i]+d.vertices[1][i])/2)/2,1e-10));}
    final raw=weighted.toJson();final marks=Map<String,dynamic>.from(raw['mesh_weights'] as Map);marks['edge_crease']=[[0,1,1],[0,1,.5]];expect(()=>MeshDocument.parse({...raw,'mesh_weights':marks}),throwsFormatException);
    marks['edge_crease']=[[0,2,1]];expect(()=>MeshDocument.parse({...raw,'mesh_weights':marks}),throwsFormatException);
    marks['edge_crease']=[[0,1,0]];expect(()=>MeshDocument.parse({...raw,'mesh_weights':marks}),throwsFormatException);
  });
}
