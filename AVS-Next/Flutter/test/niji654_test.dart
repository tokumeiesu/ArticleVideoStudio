import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_composite615.dart';
import 'niji615_test.dart' show fixture;
void main(){
 test('ordered deduplicated textured masks use source geometry, even when hidden',(){
  final doc=fixture().changed(2,(r){r['enabled']=false;r['mask_threshold']=.5;});
  final id=doc.parts[2].raw['uuid'];final d=PuppetComposite615.changeLinks(doc,1,[{'source':id,'mode':0},{'source':id,'mode':1},{'source':id,'mode':0}]);
  final plan=PuppetMeshPlan653.buildMasked654(d,d)!;expect(plan.length,1);final masks=plan.single.$3;
  expect(masks.map((m)=>m.$2),[0,1]);expect(masks.first.$1,1);expect(masks.first.$3,.5);expect(masks.first.$4.length,6);
 });
 test('solid masks do not need a texture or UV',(){
  final doc=fixture().changed(2,(r){r['type']='Mask';r.remove('textures');(r['mesh'] as Map).remove('uvs');});
  final d=PuppetComposite615.add(doc,1,2);final m=PuppetMeshPlan653.buildMasked654(d,d)!.single.$3.single;
  expect(m.$1,isNull);expect(m.$4.every((v)=>v[2]==0&&v[3]==0),isTrue);
 });
 test('special blend still refuses whole direct frame',(){final doc=fixture().changed(1,(r)=>r['blend_mode']='Multiply');expect(PuppetMeshPlan653.buildMasked654(doc,doc),isNull);});
}
