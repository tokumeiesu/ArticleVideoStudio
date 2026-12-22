import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_depth619.dart';
import 'package:avs_next/puppet_compact619.dart';
import 'package:avs_next/puppet_automesh618.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_path614.dart';
PuppetDocument fixture()=>PuppetDocument.empty('test').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),64,64);
void main(){
  test('Grid depth metadata round trip, ordinary geometry remains usable',(){
    final a=fixture().wrapGrid613(1,2),b=PuppetDepth619.write(a,1,List.generate(9,(i)=>i*.5));
    final c=PuppetDocument.parse(b.encode());expect(PuppetDepth619.read(c.parts[1]),List.generate(9,(i)=>i*.5));expect(c.tail,a.tail);expect(c.parts[2].worldVertices,a.parts[2].worldVertices);expect(PuppetGridDeformer612.directScope617(c,1),true);expect(PuppetDepth619.read(PuppetDepth619.write(c,1,null).parts[1]),null);
  });
  test('Path depths and invalid count',(){
    final a=fixture().wrapPath616(1,3);final b=PuppetDepth619.write(a,1,[0,2,-1]);expect(PuppetPath614.read(b.parts[1]).points.length,3);expect(PuppetDepth619.read(b.parts[1]),[0,2,-1]);expect(()=>PuppetDepth619.write(a,1,[1]),throwsFormatException);
  });
  test('Procedural depth operations are protected',(){
    final a=fixture().wrapGrid613(1,2).changed(1,(r)=>r['depth-ops']=[{'type':'Point'}]);expect(PuppetDepth619.editable(a,1),false);expect(()=>PuppetDepth619.write(a,1,List.filled(9,0)),throwsFormatException);
  });
  test('Compact full grid reduction, UV and payload preservation',(){
    final a=fixture(),used=List<bool>.filled(64,true),b=PuppetCompact619.create(a,1,8,8,used);expect(b.parts[1].indices.length,24);expect(b.parts[1].vertices.length,18);expect(b.tail,a.tail);expect(b.parts[1].raw['uuid'],a.parts[1].raw['uuid']);
    final c=PuppetAutoMesh618.create(a,1,8,8,used);expect(b.parts[1].indices.length,lessThan(c.parts[1].indices.length));
  });
  test('Uneven cell boundary no T junction and exact covered area',(){
    final used=[true,true,true,true,true,true,false,false,true,true,false,false,true,true,false,false];final (uv,idx)=PuppetCompact619.geometry(4,4,used);var area=0.0;
    for(var i=0;i<idx.length;i+=3){final a=idx[i]*2,b=idx[i+1]*2,c=idx[i+2]*2;final cross=(uv[b]-uv[a])*(uv[c+1]-uv[a+1])-(uv[b+1]-uv[a+1])*(uv[c]-uv[a]);expect(cross,lessThan(0));area-=cross/2;}
    expect(area,closeTo(used.where((v)=>v).length/16,1e-10));
  });
}
