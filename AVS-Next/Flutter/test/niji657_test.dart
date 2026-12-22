import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_mesh_wire657.dart';
List<Map<String,dynamic>> fixture(){
 final v=<List<double>>[[-.5,.25,0,1,.5],[.5,.25,1,1,.5],[0,-.5,.5,0,.5],[-.5,-.5,0,0,.5]];
 final tri=[for(final i in [0,1,2,0,2,3])v[i]];
 return [{'texture':1,'blend':13,'vertices':tri,'masks':<Map<String,dynamic>>[{'texture':null,'mode':1,'threshold':.375,'vertices':<List<double>>[]},{'texture':2,'mode':0,'threshold':.625,'vertices':tri}]}];
}
void main(){
 test('PMB2 shared indexed fixture and empty mask',(){final b=PuppetMeshWire657.encode(320,180,fixture())!;final p=File('../Tests/niji657_fixture.hex');expect(b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join(),(p.existsSync()?p:File('Tests/niji657_fixture.hex')).readAsStringSync().trim());});
 test('different UV stays distinct',(){final a=fixture();a[0]['vertices']=<List<double>>[[0,0,0,0,1],[0,0,1,0,1],[0,0,0,0,1]];final b=ByteData.sublistView(PuppetMeshWire657.encode(320,180,a)!);expect(b.getUint32(24,Endian.little),2);expect(b.getUint32(28,Endian.little),3);});
 test('nonfinite and incomplete geometry rejected',(){final a=fixture();(a[0]['vertices'] as List<List<double>>)[0][0]=double.nan;expect(PuppetMeshWire657.encode(320,180,a),isNull);a[0]['vertices']=<List<double>>[[0,0,0,0,1]];expect(PuppetMeshWire657.encode(320,180,a),isNull);});
}
