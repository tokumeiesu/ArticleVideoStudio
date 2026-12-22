import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_uv.dart';

double volume(MeshDocument d)=>d.faces.fold<double>(0,(s,f)=>s+MeshUv.dot(d.vertices[f[0]],MeshUv.cross(d.vertices[f[1]],d.vertices[f[2]]))/6);
void main(){
  test('overlapping convex boxes, all three operations and UV/material provenance',(){
    final original=MeshDocument.initial().edit(rotation:[0,0,0]),a=original.withUv(MeshUv.unwrap(original.vertices,original.faces)).addMaterial();
    final b=original;const offset=[.7,.3,.15];const scale=.8;
    final expected=(1+.8-.7)*(1+.8-.3)*1.6;
    for(final op in ['union','difference','intersection']){
      final d=MeshConvexBoolean.evaluate(a,b,operation:op,material:1,offset:offset,scale:scale,angle:0);
      expect(volume(d),closeTo(op=='union'?8+8*scale*scale*scale-expected:op=='difference'?8-expected:expected,1e-6));
      expect(d.uv!.length,d.faces.length*3);expect(d.logicalFaces,isNotNull);expect(d.faceSlots.contains(1),isTrue);
      expect(d.boundaryEdges(),isEmpty);expect(a.vertices.length,8);
      expect(MeshDocument.parse(d.toJson()).faces.length,d.faces.length);
    }
  });
  test('disjoint union, empty intersection, cavity difference and coplanar rejection',(){
    final a=MeshDocument.initial(),b=a;
    final u=MeshConvexBoolean.evaluate(a,b,operation:'union',material:0,offset:[2.4,.2,.1],scale:.5,angle:0);
    expect(volume(u),closeTo(9,1e-6));
    expect(()=>MeshConvexBoolean.evaluate(a,b,operation:'intersection',material:0,offset:[2.4,.2,.1],scale:.5,angle:0),throwsFormatException);
    final d=MeshConvexBoolean.evaluate(a,b,operation:'difference',material:0,offset:[.1,.2,.1],scale:.4,angle:17);
    expect(volume(d),closeTo(8-8*.4*.4*.4,1e-6));expect(d.boundaryEdges(),isEmpty);
    expect(()=>MeshConvexBoolean.evaluate(a,b,operation:'union',material:0,offset:[0,0,0],scale:1,angle:0),throwsFormatException);
  });
  test('open mesh is rejected',(){final a=MeshDocument.initial();final b=a.geometry([[0,0,0],[1,0,0],[0,1,0]],[[0,1,2]]);expect(()=>MeshConvexBoolean.evaluate(a,b,operation:'difference',material:0),throwsFormatException);});
}
