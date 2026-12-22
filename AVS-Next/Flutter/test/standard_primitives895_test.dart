import 'dart:convert';
import 'dart:io';
import 'package:avs_next/mesh_editor.dart';
import 'package:flutter_test/flutter_test.dart';

double dot(List<double> a,List<double> b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];

void main(){
  test('new primitive counts, exact logical polygons and round trip', (){
    const expected=<String,(int,int,int,double)>{
      'sphere':(482,960,512,180),'icosphere':(42,80,80,180),
      'cylinder':(64,124,34,30),'cone':(33,62,33,30),
      'torus':(576,1152,576,180),'cube':(8,12,6,0),'plane':(4,2,1,0),
    };
    for(final MapEntry(key:kind,value:(v,f,p,angle)) in expected.entries){
      final d=MeshDocument.createPrimitive842(kind);
      expect(d.vertices.length,v,reason:kind);
      expect(d.faces.length,f,reason:kind);
      expect(d.logicalTopology.groups.length,p,reason:kind);
      expect(d.smoothAngle,angle,reason:kind);
      final encoded=jsonEncode(d.toJson()), reopened=MeshDocument.parse(jsonDecode(encoded));
      expect(reopened.vertices,d.vertices,reason:kind);
      expect(reopened.faces,d.faces,reason:kind);
      expect(reopened.smoothAngle,d.smoothAngle,reason:kind);
      expect(reopened.logicalTopology.groups.length,p,reason:kind);
    }
  });

  test('legacy analytic sphere and cylinder keep vertex IDs and topology', (){
    for(final (kind,v,f) in [('sphere',62,120),('cylinder',26,48)]){
      final old={'schema':1,'primitive':kind,'rotation':[0,0,0],'scale':[1,1,1],'rgb':[100,120,140]};
      final d=MeshDocument.parse(old);
      expect(d.toJson(),old);
      expect(d.vertices.length,v);
      expect(d.faces.length,f);
      final changed=d.replacePrimitive895(kind);
      expect(changed.toJson()['schema'],2);
      expect(changed.rgb,d.rgb);
      expect(changed.vertices.length,greaterThan(v));
      expect(changed.faces.length,greaterThan(f));
      expect(d.toJson(),old);
    }
  });

  test('caps stay hard, curved sides interpolate shared vertex normals', (){
    for(final kind in ['cylinder','cone']){
      final d=MeshDocument.createPrimitive842(kind);
      final cap=d.faces.indexWhere((f)=>f.every((i)=>d.vertices[i][1]==-1));
      expect(cap,isNonNegative);
      expect(d.cornerNormals[cap].map((n)=>n[1]),everyElement(closeTo(-1,1e-10)));
      final i=d.faces[cap][0];
      final sideFaces=[for(var f=0;f<d.faces.length;f++)if(d.faces[f].contains(i)
            &&d.faces[f].any((j)=>d.vertices[j][1]!=-1))f];
      expect(sideFaces.length,greaterThanOrEqualTo(2));
      final ns=sideFaces.map((f)=>d.cornerNormals[f][d.faces[f].indexOf(i)]).toList();
      expect(ns.every((n)=>dot(n,ns.first)>.999999),isTrue,reason:kind);
      expect(ns.every((n)=>n[1]>-.9),isTrue,reason:kind);
    }
  });

  test('new sphere added in edit mode keeps preceding vertices and logical faces', (){
    final box=MeshDocument.createPrimitive842('cube');
    final joined=box.appendPrimitive('sphere');
    expect(joined.vertices.take(8),box.vertices);
    expect(joined.faces.take(12),box.faces);
    expect(joined.vertices.length,490);
    expect(joined.logicalTopology.groups.length,518);
  });

  test('optional actual factory fixtures for native GPU render', () async {
    final out=Platform.environment['AVS_PRIMITIVE_CAPTURE895'];
    if(out==null)return;
    await Directory(out).create(recursive:true);
    final old=MeshDocument.initial().edit(primitive:'sphere',rotation:[0,0,0],rgb:[168,168,168]);
    final next=MeshDocument.createPrimitive842('sphere').edit(rgb:[168,168,168]);
    for(final (name,mesh) in [('LegacySphere895',old),('StandardSphere895',next)]){
      await File('$out/$name.avsm').writeAsString(jsonEncode(mesh.toJson()));
    }
  });
}
