import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/mesh_uv.dart';
void main(){
  test('closed cube bisect, UV and cap material, round trip',(){
    final cube=MeshDocument.initial();final d=cube.addMaterial().assignMaterial({0,1},1).withUv(MeshUv.unwrap(cube.vertices,cube.faces));
    for(final side in [-1,1]){final half=d.bisect(0,.2,side,cap:true,material:1);expect(half.boundaryEdges(),isEmpty);expect(half.vertices.every((p)=>side*(p[0]-.2)>=-1e-8),isTrue);expect(half.uv!.length,half.faces.length*3);final caps=[for(var i=0;i<half.faces.length;i++)if(half.faces[i].every((j)=>(half.vertices[j][0]-.2).abs()<1e-8))i];expect(caps,isNotEmpty);for(final i in caps){expect(half.slotAt(i),1);expect(side*MeshDocument.normal(half.vertices,half.faces[i])[0],lessThan(0));}expect(MeshDocument.parse(jsonDecode(jsonEncode(half.toJson()))).toJson(),half.toJson());}
    expect(d.bisect(0,0,0).boundaryEdges(),isEmpty);expect(d.faces.length,12);
  });
  test('delete and fill one triangular hole; reject open cap and non-boundary',(){final d=MeshDocument.initial(),hole=d.deleteFaces({0});expect(hole.boundaryEdges().length,3);expect(hole.fillBoundary(hole.boundaryEdges(),vertexMode:false).boundaryEdges(),isEmpty);expect(()=>hole.bisect(0,0,1,cap:true),throwsFormatException);expect(()=>d.fillBoundary({0},vertexMode:false),throwsFormatException);expect(()=>d.deleteFaces({for(var i=0;i<d.faces.length;i++)i}),throwsFormatException);});
  test('boundary sweep shares new endpoints and rejects parallel or interior edges',(){final d=MeshDocument.initial().geometry([[0,0,0],[1,0,0],[1,1,0],[0,1,0]],[[0,1,2],[0,2,3]]);final b=d.boundaryEdges();final tube=d.extrudeBoundary(b,2,.25);expect(tube.vertices.length,8);expect(tube.faces.length,10);expect(tube.boundaryEdges().length,4);expect(()=>d.extrudeBoundary(b,0,.25),throwsFormatException);final inside={for(var i=0;i<d.edges.length;i++)if(!b.contains(i))i};expect(()=>d.extrudeBoundary(inside,2,.25),throwsFormatException);});
}
