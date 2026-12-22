import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_composite615.dart';
import 'niji615_test.dart' show fixture;
void main(){
 test('all standard editor blend identifiers transfer unchanged',(){
  for(final id in PuppetComposite615.modes.keys){final d=fixture().changed(1,(r)=>r['blend_mode']=id);final plan=PuppetMeshPlan653.buildBlend655(d,d)!;expect(plan.any((p)=>p.$4==id),isTrue);}
 });
 test('special blend and ordered masks coexist',(){
  final a=fixture().changed(1,(r)=>r['blend_mode']='Multiply').changed(2,(r)=>r['enabled']=false);
  final d=PuppetComposite615.add(a,1,2);final p=PuppetMeshPlan653.buildBlend655(d,d)!.single;expect(p.$4,1);expect(p.$3.single.$2,0);
 });
 test('unsupported modes still refuse direct rendering',(){
  for(final id in [7,8,14,15,16,17,18]){final d=fixture().changed(1,(r)=>r['blend_mode']=id);expect(PuppetMeshPlan653.buildBlend655(d,d),isNull);}
 });
}
