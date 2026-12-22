import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_mesh_wire657.dart';
import 'package:avs_next/puppet_mesh_static658.dart';
import 'niji657_test.dart' show fixture;
String hex(Iterable<int> b)=>b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();
String readFixture(String name){final p=File('../Tests/niji658_$name.hex');return (p.existsSync()?p:File('Tests/niji658_$name.hex')).readAsStringSync().trim();}
void main(){
 test('static and dynamic match shared fixtures',(){final s=PuppetMeshStatic658.split(PuppetMeshWire657.encode(320,180,fixture())!);expect(hex(s.topology),readFixture('topology'));expect(hex(s.packet(7)),readFixture('dynamic'));});
 test('pose and resolution preserve topology; UV edit invalidates',(){final a=fixture();final s=PuppetMeshStatic658.split(PuppetMeshWire657.encode(320,180,a)!);final vertices=a[0]['vertices'] as List<List<double>>;for(final v in vertices.toSet()){v[0]+=.125;v[4]=.25;}final b=PuppetMeshStatic658.split(PuppetMeshWire657.encode(1920,1080,a)!);expect(PuppetMeshStatic658.same(s.topology,b.topology),isTrue);expect(hex(s.dynamicFields),isNot(hex(b.dynamicFields)));vertices[0][2]=.125;final c=PuppetMeshStatic658.split(PuppetMeshWire657.encode(1920,1080,a)!);expect(PuppetMeshStatic658.same(b.topology,c.topology),isFalse);});
 test('lease release is idempotent',(){final l=PuppetTopologyLease658()..token=7;final released=<int>[];l.clear(released.add);l.clear(released.add);expect(released,[7]);expect(l.template,isNull);expect(l.token,0);});
}
