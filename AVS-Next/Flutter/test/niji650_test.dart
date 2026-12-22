import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_timeline642.dart';
import 'package:avs_next/puppet_physics639.dart';
import 'niji642_test.dart' show animated642;

void main(){
  test('numeric checkpoint restores driver and output and rejects other session',(){
    final doc=animated642(physics:true),animation=PuppetAnimation642.read(doc,'Move'),t=PuppetTimeline642(doc,animation),s=t.physics;
    s.step(t.inputs(0),0);s.step(t.inputs(.1),1/30);
    final cp=s.checkpoint650(),out=Map.of(s.outputs);
    final expected=s.step(t.inputs(.2),1/30).document.encode();
    s.step(t.inputs(.7),1/30);s.restore650(cp);
    expect(s.outputs,out);expect(s.step(t.inputs(.2),1/30).document.encode(),expected);
    expect(()=>PuppetPhysicsSession639(doc).restore650(cp),throwsArgumentError);
  });
  test('long forward and backward seek matches fresh history, fewer steps',(){
    final doc=animated642(physics:true),a=PuppetAnimation642.read(doc,'Move'),t=PuppetTimeline642(doc,a),before=doc.encode();
    final finalPose=t.evaluate(22.5).document.encode();expect(t.checkpointCount650,12);
    final mid=t.evaluate(12.4).document.encode();expect(t.lastIntegratedSteps650,12);
    expect(mid,PuppetTimeline642(doc,a).evaluate(12.4).document.encode());
    expect(t.evaluate(22.5).document.encode(),finalPose);expect(t.lastIntegratedSteps650,15);
    t.evaluate(22.5);expect(t.lastIntegratedSteps650,0);expect(doc.encode(),before);
    t.reset();expect(t.checkpointCount650,0);expect(t.currentStep650,-1);
  });
  test('cooperative cancellation keeps only completed steps and resumes exactly',()async{
    final doc=animated642(physics:true),a=PuppetAnimation642.read(doc,'Move'),t=PuppetTimeline642(doc,a);
    var calls=0;final cancelled=await t.evaluateAsync650(12,cancelled:()=>++calls>20);
    expect(cancelled,isNull);expect(t.currentStep650,greaterThanOrEqualTo(0));expect(t.currentStep650,lessThan(360));
    final actual=await t.evaluateAsync650(12);
    expect(actual!.document.encode(),PuppetTimeline642(doc,a).evaluate(12).document.encode());
  });
  test('static seek after 10 seconds still samples animation at requested time',()async{
    final doc=animated642(),a=PuppetAnimation642.read(doc,'Move'),t=PuppetTimeline642(doc,a);
    expect((await t.evaluateAsync650(3600))!.document.encode(),t.evaluate(1).document.encode());
    expect(t.checkpointCount650,0);
  });
}
