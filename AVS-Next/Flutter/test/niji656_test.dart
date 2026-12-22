import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_mesh_wire656.dart';
List<List<double>> vertices()=>[[-.5,.25,0,1,.5],[.5,.25,1,1,.5],[0,-.5,.5,0,.5]];
List<Map<String,dynamic>> fixture()=>[{'texture':0x123456789abc,'blend':13,'vertices':vertices(),'masks':<Map<String,dynamic>>[{'texture':null,'mode':1,'threshold':.375,'vertices':<List<double>>[]},{'texture':2,'mode':0,'threshold':.625,'vertices':vertices()}]}];
void main(){
 test('PMB1 fixed little endian shared fixture',(){
  final bytes=PuppetMeshWire656.encode(320,180,fixture())!;
  final path=File('../Tests/niji656_fixture.hex');final expected=(path.existsSync()?path:File('Tests/niji656_fixture.hex')).readAsStringSync().trim();
  expect(bytes.length,204);expect(bytes.map((b)=>b.toRadixString(16).padLeft(2,'0')).join(),expected);
 });
 test('bad counts and nonfinite coordinates rejected',(){
  final a=fixture();expect(PuppetMeshWire656.encode(321,180,a),isNull);a[0]['blend']=256;expect(PuppetMeshWire656.encode(320,180,a),isNull);a[0]['blend']=13;(a[0]['vertices'] as List<List<double>>)[0][0]=double.nan;expect(PuppetMeshWire656.encode(320,180,a),isNull);
 });
 test('empty frame and malformed mask geometry',(){
  expect(PuppetMeshWire656.encode(320,180,[])!.length,16);final a=fixture();(a[0]['masks'] as List<Map<String,dynamic>>)[0]['vertices']=<List<double>>[[0,0,0,0,1]];expect(PuppetMeshWire656.encode(320,180,a),isNull);
 });
}
