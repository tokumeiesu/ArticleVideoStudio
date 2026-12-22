import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_physics639.dart';
import 'niji719_test.dart' show branches719;

void main(){
  test('failed Path frame restores every driver; retry matches uninterrupted solver',(){
    // The second branch has an extreme but finite authored translation.
    // Its root exceeds the physics bound while the first branch is valid.
    final original=branches719(2);
    const key=PuppetKey609(0,2,0);
    final doc=key.write(original,4,[8e8,8e8,8e8,8e8]);
    final saved=doc.encode(),session=PuppetPhysicsSession639(doc),control=PuppetPhysicsSession639(doc);
    expect(session.issues,isEmpty);expect(session.pathCount690,2);
    for(var i=0;i<12;i++){
      expect(session.step({},1/60).unsupported,0);control.step({},1/60);
    }
    final before=session.currentPose690({}),out=Map.of(session.outputs);
    session.step({0:key.position(doc)},1/60);
    expect(session.rolledBack730,true);expect(session.runtimeIssues,isNotEmpty);
    expect(session.outputs,out);expect(()=>session.checkpoint650(),throwsStateError);
    final restored=session.currentPose690({});
    for(final index in [3,5]){expect(restored.document.parts[index].vertices,before.document.parts[index].vertices);}
    // Repeated rejected frames cannot advance or erase valid solver history.
    session.step({0:key.position(doc)},1/60);expect(session.rolledBack730,true);
    final after=session.step({},1/60),expected=control.step({},1/60);
    expect(session.rolledBack730,false);expect(session.runtimeIssues,isEmpty);
    for(final index in [3,5]){expect(after.document.parts[index].vertices,expected.document.parts[index].vertices);}
    expect(session.checkpoint650().pathStates690.keys,unorderedEquals([2,4]));
    expect(doc.encode(),saved);
  });
}
