import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_timeline642.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_composite615.dart';
import 'niji642_test.dart' show animated642;
import 'niji615_test.dart' show fixture;

void main(){
  test('read-only render session reuses exact held animation pose and invalidates on seek/reset',()async{
    final doc=animated642(),a=PuppetAnimation642.read(doc,'Move');
    final t=PuppetTimeline642(doc,a,reuseStaticPose664:true),before=doc.encode();
    final last=t.evaluate(1),held=await t.evaluateAsync650(3);
    expect(identical(last,held),isTrue);expect(t.staticEvaluations664,1);
    final middle=t.evaluate(.5);expect(identical(last,middle),isFalse);
    expect(middle.document.encode(),PuppetTimeline642(doc,a).evaluate(.5).document.encode());
    expect(t.staticEvaluations664,2);
    t.reset();expect(identical(t.evaluate(1),last),isFalse);expect(t.staticEvaluations664,1);
    expect(doc.encode(),before);
  });
  test('editor opt-out and physics keep original evaluation semantics',(){
    final d=animated642(),a=PuppetAnimation642.read(d,'Move'),t=PuppetTimeline642(d,a);
    expect(identical(t.evaluate(1),t.evaluate(2)),isFalse);
    final p=animated642(physics:true),s=PuppetTimeline642(p,PuppetAnimation642.read(p,'Move'),reuseStaticPose664:true);
    s.evaluate(.1);s.evaluate(.2);expect(s.currentStep650,6);expect(s.staticEvaluations664,0);
  });
  test('GPU affine plan is reused only for the same pose and framing',(){
    final d=animated642(),t=PuppetTimeline642(d,PuppetAnimation642.read(d,'Move'),reuseStaticPose664:true),cache=PuppetAffinePlanCache664();
    final a=cache.resolve(t.evaluate(1),d)!;expect(identical(a,cache.resolve(t.evaluate(2),d)),isTrue);expect(cache.builds664,1);
    final b=cache.resolve(t.evaluate(.5),d)!;expect(identical(a,b),isFalse);expect(cache.builds664,2);
    cache.resolve(t.evaluate(.5),d.editRoot((_){}));expect(cache.builds664,3);
    cache.clear();expect(cache.builds664,0);
  });
  test('opposite mask modes share geometry but retain draw order and thresholds',(){
    final d=fixture().changed(2,(r){r['enabled']=false;r['mask_threshold']=.5;});
    final id=d.parts[2].raw['uuid'];
    final doc=PuppetComposite615.changeLinks(d,1,[{'source':id,'mode':0},{'source':id,'mode':1}]);
    final masks=PuppetMeshPlan653.buildAffine659(doc,doc)!.single.$3;
    expect(masks.map((m)=>m.$2),[0,1]);expect(masks.map((m)=>m.$3),[.5,.5]);expect(identical(masks[0].$4,masks[1].$4),isTrue);
  });
}
