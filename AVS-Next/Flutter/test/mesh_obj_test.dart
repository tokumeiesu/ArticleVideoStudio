import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/mesh_obj.dart';
import 'package:avs_next/mesh_editor.dart';

MeshDocument parse(String s)=>MeshObj.decode(utf8.encode(s));
const square='v 10 20 0\nv 14 20 0\nv 14 22 0\nv 10 22 0\n';
void main(){
  test('convex quad with negative indices, centering, winding and ignored metadata',(){
    final d=parse('${square}v 1000 1000 1000\nvt 0 0\nvn 0 0 1\nmtllib nonexistent.mtl\nusemtl red\ng quad\nf -5/1/1 -4/1/1 -3/1/1 -2/1/1\n');
    expect(d.custom,isTrue);expect(d.vertices,[[-1,-.5,0],[1,-.5,0],[1,.5,0],[-1,.5,0]]);expect(d.faces,[[0,1,2],[0,2,3]]);
    expect(MeshDocument.parse(d.toJson()).toJson(),d.toJson());
    expect(MeshDocument.normal(d.vertices,d.faces[0])[2],greaterThan(0));
  });
  test('triangle and normals-only references',(){
    final d=parse('${square}vn 0 0 1\nf 1//1 2//1 3//1\n');expect(d.faces,[[0,1,2]]);
  });
  test('reject unsafe unsupported and malformed geometry',(){
    for(final s in ['${square}f 1 3 2 4','${square}f 1 1 2','${square}f 1 2 9','${square}f 0 2 3','${square}f -9 2 3','${square}f 1/1 2/1 3/1','${square}f 1// 2 3','${square}f 1 2 3\nl 1 2','v NaN 0 0\n','v 0 0 0\nv 1 0 0\nv 1 1 0\nv 0 1 1\nf 1 2 3 4','v 0 0 0\nv 2 0 0\nv 1 .2 0\nv 2 2 0\nv 0 2 0\nf 1 2 3 4 5','v 0 0 0\nv 1 0 0\nv 2 0 0\nf 1 2 3']){
      expect(()=>parse(s),throwsFormatException,reason:s);
    }
    expect(()=>parse('${List.filled(MeshDocument.maxVertices+1,'v 0 0 0').join('\n')}\nf 1 2 3'),throwsFormatException);
    expect(()=>parse('$square${List.filled(MeshDocument.maxFaces+1,'f 1 2 3').join('\n')}'),throwsFormatException);
    expect(()=>MeshObj.decode(List.filled(MeshObj.maxBytes+1,32)),throwsFormatException);
  });
  test('export one-based indices and baked transformation',(){
    final d=MeshDocument.initial().edit(rotation:[0,90,0],scale:[.5,1,1]);
    final obj=MeshObj.encode(d);expect(obj,contains('f 1 2 3\n'));final first=obj.split('\n')[1].split(' ').skip(1).map(double.parse).toList();
    for(var i=0;i<3;i++){expect(first[i],closeTo(d.transform(d.vertices.first)[i],1e-12));}
    final again=parse(obj);expect(again.vertices.length,8);expect(again.faces,d.faces);
  });
}
