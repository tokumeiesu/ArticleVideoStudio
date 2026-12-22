import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'niji658_test.dart' show hex,readFixture;
import 'dart:io';
void main(){
 test('PMD4 fixture with independent mask geometry',(){
  final g=PuppetAffineGeometry659(<List<double>>[[-.5,.25,0,1,.5],[.5,.25,1,1,.5],[0,-.5,.5,0,.5],[-.5,-.5,0,0,.5]],[0,1,2,0,2,3],[.25,.125,.3,-.2,.5,-.1]);
  final empty=PuppetAffineGeometry659([],[],g.rows);
  final p=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':13,'geometry':g,'masks':<Map<String,dynamic>>[{'texture':null,'mode':1,'threshold':.375,'geometry':empty},{'texture':2,'mode':0,'threshold':.625,'geometry':g}]}])!;
  expect(hex(p.topology),readFixture('topology'));final f=File('../Tests/niji659_affine.hex');expect(hex(p.packet(7)),(f.existsSync()?f:File('Tests/niji659_affine.hex')).readAsStringSync().trim());
 });
 test('preserve distinct indices even if identical posed vertices',(){final g=PuppetAffineGeometry659.build([1,2,1,2,3,4],[0,0,0,0,1,1],[0,1,2,2,1,0],[1,0,0,1,0,0],0,0,1,1)!;expect(g.vertices.length,3);expect(g.indices,[0,1,2,2,1,0]);expect(g.rows[2],closeTo(1/384,1e-12));});
 test('precision and malformed indices fall back',(){expect(PuppetAffineGeometry659.build([0,0,1e8,0,0,1],[0,0,1,0,0,1],[0,1,2],[1,0,0,1,0,0],0,0,1,1),isNull);expect(PuppetAffineGeometry659.build([0,0,1,0,0,1],[0,0,1,0,0,1],[0,1,3],[1,0,0,1,0,0],0,0,1,1),isNull);});
}
