import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/niji_live_physics640.dart';
import 'niji641_test.dart' show base641,grid641;
void main(){
 test('normal Part projects the same canonical frame',(){
  final d=base641(),p=PuppetMeshPlan653.build(d,d)!;
  expect(p.length,1);expect(p.single.$2.length,6);
  final ys=p.single.$2.map((v)=>v[1]).toList()..sort();
  expect(ys.first,closeTo(-412/432,1e-7));expect(ys.last,closeTo(412/432,1e-7));
  expect(p.single.$2.every((v)=>v[2]>=0&&v[2]<=1&&v[3]>=0&&v[3]<=1),isTrue);
 });
 test('posed grid transfers deformed positions in fixed framing',(){
  final d=grid641(),s=NijiLivePhysics640(d),pose=s.evaluate({0:(1.0,0.0)},0);
  expect(pose.unsupported,0);final a=PuppetMeshPlan653.build(d,d)!,b=PuppetMeshPlan653.build(pose.document,d)!;
  expect(a.single.$2.first[0],isNot(b.single.$2.first[0]));
 });
 test('mask and nonnormal blend select whole-model fallback',(){
  final d=base641();expect(PuppetMeshPlan653.build(d.changed(1,(r)=>r['blend_mode']=1),d),isNull);
  expect(PuppetMeshPlan653.build(d.changed(1,(r)=>r['masked_by']=[123456]),d),isNull);
 });
}
