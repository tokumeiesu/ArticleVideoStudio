import 'dart:convert';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  test('non-destructive convex bevel selectors and stack provenance',(){
    final base=MeshDocument.initial().logicalTopology.freeze();
    final e=base.edges.indexWhere((x)=>x[0]==0&&x[1]==1);
    final d=base.withWeights(base.weights.edit(base,{e},.5,edge:true,bevel:true));
    const m=MeshModifier('convex_bevel',axis:2,offset:.2,count:1);
    final stack=d.withModifiers([m]);
    expect(stack.vertices,d.vertices);expect(stack.weights.edgeBevel,d.weights.edgeBevel);
    final committed=MeshConvexBevel.apply(d,{e},.2,edge:true,weighted:true);
    expect(stack.evaluated.toJson(),committed.toJson());
    expect(stack.applyFirstModifier().toJson(),committed.toJson());
    expect(stack.withModifiers([m.edit(enabled:false)]).evaluated.toJson(),d.toJson());
    expect(base.withModifiers([m]).evaluated.toJson(),base.toJson());
    for(final mode in [0,1]){
      final b=base.withModifiers([m.edit(axis:mode,offset:.3,count:2)]);
      expect(b.evaluated.logicalFaces!.length,30);expect(b.evaluated.boundaryEdges(),isEmpty);
    }
    final reloaded=MeshDocument.parse(jsonDecode(jsonEncode(stack.toJson())));
    expect(reloaded.evaluated.toJson(),stack.evaluated.toJson());
    final later=stack.withModifiers([m,const MeshModifier('catmull_clark',offset:0,count:1)]);
    expect(later.evaluated.vertices.length,greaterThan(stack.evaluated.vertices.length));
    expect(()=>base.withModifiers([m.edit(offset:0)]),throwsFormatException);
  });
  test('selected vertex, edge, weighted depth and logical partition survive serialization',(){
    final d=MeshDocument.initial().logicalTopology.freeze();
    final e=d.edges.indexWhere((x)=>x[0]==0&&x[1]==1);
    expect(MeshConvexBevel.angleEdges(d,30).length,12);
    expect(MeshConvexBevel.angleEdges(d,100),isEmpty);
    final v=MeshConvexBevel.apply(d,{0},.1,edge:false);
    expect(v.vertices.length,10);expect(v.faces.length,16);expect(v.logicalFaces!.length,7);expect(v.boundaryEdges(),isEmpty);
    final b=MeshConvexBevel.apply(d,{e},.1,edge:true);
    expect(b.vertices.length,10);expect(b.faces.length,16);expect(b.logicalFaces!.length,7);expect(b.boundaryEdges(),isEmpty);
    final w=d.withWeights(d.weights.edit(d,{e},.5,edge:true,bevel:true));
    final weighted=MeshConvexBevel.apply(w,{e},.2,edge:true,weighted:true);
    expect(weighted.toJson(),b.toJson());expect(weighted.weights.isEmpty,isTrue);
    expect(MeshDocument.parse(jsonDecode(jsonEncode(weighted.toJson()))).toJson(),weighted.toJson());
    final other=d.edges.indexWhere((x)=>x[0]==0&&x[1]==3);
    final adjacent=MeshConvexBevel.apply(d,{e,other},.1,edge:true);
    expect(adjacent.boundaryEdges(),isEmpty);expect(adjacent.logicalFaces!.length,8);
    expect(()=>MeshConvexBevel.apply(d,{d.edges.indexWhere((x)=>x[0]==0&&x[1]==2)},.1,edge:true),throwsFormatException);
    final blocked=w.withWeights(w.weights.edit(w,{0},1,edge:false,bevel:false));
    expect(()=>MeshConvexBevel.apply(blocked,{e},.1,edge:true,weighted:true),throwsFormatException);
    final unaffected=w.withWeights(w.weights.edit(w,{6},.7,edge:false,bevel:false));
    final keep=MeshConvexBevel.apply(unaffected,{e},.1,edge:true,weighted:true);
    expect(keep.weights.vertexCrease.values.single,.7);
  });
  test('segmented and connected bevel, including all cube edges',(){
    final d=MeshDocument.initial().logicalTopology.freeze();
    final e=d.edges.indexWhere((x)=>x[0]==0&&x[1]==1),other=d.edges.indexWhere((x)=>x[0]==0&&x[1]==3);
    for(var segments=1;segments<=8;segments++){
      final single=MeshConvexBevel.apply(d,{e},.3,edge:true,segments:segments);
      expect(single.logicalFaces!.length,6+segments);expect(single.boundaryEdges(),isEmpty);
    }
    final adjacent=MeshConvexBevel.apply(d,{e,other},.3,edge:true,segments:3);
    expect(adjacent.boundaryEdges(),isEmpty);expect(adjacent.logicalFaces!.length,12);
    final weighted=d.withWeights(d.weights.edit(d,{e,other},.5,edge:true,bevel:true));
    final half=MeshConvexBevel.apply(weighted,{e,other},.6,edge:true,weighted:true,segments:3);
    expect(half.toJson(),adjacent.toJson());expect(half.weights.isEmpty,isTrue);
    final all=MeshConvexBevel.apply(d,MeshConvexBevel.angleEdges(d,30),.3,edge:true,segments:2);
    expect(all.boundaryEdges(),isEmpty);expect(all.logicalFaces!.length,30);
    expect(MeshDocument.parse(jsonDecode(jsonEncode(all.toJson()))).toJson(),all.toJson());
  });
  test('cap material, face-local UV and weighted vertex cut',(){
    final base=MeshDocument.initial().logicalTopology.freeze();
    // A constant per-face UV chart is affine and makes provenance explicit.
    final uv=List<Offset>.filled(base.faces.length*3,Offset.zero);
    for(var i=0;i<base.logicalFaces!.length;i++){
      for(final f in base.logicalFaces![i]){for(var j=0;j<3;j++){uv[3*f+j]=Offset(i/10,.25);}}
    }
    final d=base.withUv(uv).addMaterial();
    final w=d.withWeights(d.weights.edit(d,{0},.5,edge:false,bevel:true));
    final r=MeshConvexBevel.apply(w,{0},.2,edge:false,weighted:true,material:1);
    expect(r.weights.isEmpty,isTrue);expect(r.uv!.length,r.faces.length*3);
    for(var i=0;i<base.logicalFaces!.length;i++){
      for(final f in r.logicalFaces![i]){expect(r.slotAt(f),0);for(var j=0;j<3;j++){expect((r.uv![3*f+j]-Offset(i/10,.25)).distance,lessThan(1e-8));}}
    }
    for(final f in r.logicalFaces!.last){expect(r.slotAt(f),1);}
    expect(MeshConvexBevel.apply(d,{0},.1,edge:false,material:1).toJson(),r.toJson());
    expect(()=>MeshConvexBevel.apply(d.deleteFaces({0}),{0},.1,edge:false),throwsFormatException);
  });

}
