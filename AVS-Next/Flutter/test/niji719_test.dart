import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path_nested671.dart';
import 'package:avs_next/puppet_path_physics690.dart';
import 'package:avs_next/puppet_physics639.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji708_test.dart' show mixed708;

// One static parent, N separate dynamic branches. Clone the existing Part
// texture reference (not the parameter bindings) and assign distinct UUIDs.
PuppetDocument branches719(int count){
  final base=mixed708(false).changed(2,(r)=>r['physics']=PuppetPathPhysics690.defaults('Pendulum'));
  return base.changed(1,(r){
    final kids=r['children'] as List;
    final seed=kids.first;
    for(var i=1;i<count;i++){
      final copy=jsonDecode(jsonEncode(seed)) as Map<String,dynamic>;
      copy['uuid']=9000+2*i;copy['name']='Path $i';
      copy['physics']=PuppetPathPhysics690.defaults(i.isOdd?'SpringPendulum':'Pendulum');
      final leaf=(copy['children'] as List).single as Map;
      leaf['uuid']=9001+2*i;leaf['name']='Leaf $i';kids.add(copy);
    }
  });
}
void main(){
  test('siblings receive their own offsets and one callback each',(){
    final doc=branches719(2),saved=doc.encode(),calls=<int,int>{};
    expect(PuppetPathNested671.mixedScope708(doc,1),true);
    expect(NijiLiveRig641.validate(doc).paths,3);
    final pose=PuppetPose606.evaluate(doc,{},pathPhysics690:(part,delta){
      calls[part.index]=(calls[part.index]??0)+1;
      return part.index==2?[1.0,2.0,1.0,2.0]:[-3.0,4.0,-3.0,4.0];
    });
    expect(calls,{2:1,4:1});expect(pose.unsupported,0);
    for(final (index,dx,dy) in [(3,1.0,2.0),(5,-3.0,4.0)]){
      final before=doc.parts[index].vertices,after=pose.document.parts[index].vertices;
      for(var i=0;i<before.length;i+=2){
        expect(after[i],closeTo(before[i]+dx,1e-7));
        expect(after[i+1],closeTo(before[i+1]+dy,1e-7));
      }
    }
    expect(doc.encode(),saved);
  });
  test('one invalid driver rejects all mixed tree patches',(){
    final doc=branches719(2);
    final pose=PuppetPose606.evaluate(doc,{},pathPhysics690:(part,delta)=>part.index==2?[1.0,2.0,1.0,2.0]:[double.nan]);
    expect(pose.unsupported,1);
    for(final index in [3,5]){expect(pose.document.parts[index].vertices,doc.parts[index].vertices);}
    expect(pose.pathOffsets671,isEmpty);
  });
  test('mixed solver states are independent and checkpointed together',(){
    final doc=branches719(2),single=PuppetPhysicsSession639(branches719(1)),session=PuppetPhysicsSession639(PuppetDocument.parse(doc.encode()));
    expect(session.issues,isEmpty);expect(session.pathCount690,2);
    final initial=session.step({},0);single.step({},0);
    for(var i=0;i<30;i++){
      final pose=session.step({},1/60),alone=single.step({},1/60);
      expect(pose.unsupported,0);expect(alone.unsupported,0);
      expect(pose.document.parts[3].vertices,alone.document.parts[3].vertices);
    }
    expect(session.runtimeIssues,isEmpty);
    final before=session.currentPose690({}),cp=session.checkpoint650();
    expect(cp.pathStates690.keys,unorderedEquals([2,4]));
    final after=session.step({},1/60);session.restore650(cp);
    for(final index in [3,5]){expect(session.currentPose690({}).document.parts[index].vertices,before.document.parts[index].vertices);}
    final replay=session.step({},1/60);
    for(final index in [3,5]){expect(replay.document.parts[index].vertices,after.document.parts[index].vertices);}
    session.reset();final reset=session.step({},0);
    for(final index in [3,5]){expect(reset.document.parts[index].vertices,initial.document.parts[index].vertices);}
  });
  test('32-driver limit applies to the entire model, no partial admission',(){
    final max=branches719(32),overflow=branches719(33);
    expect(PuppetPathPhysics690.withinBudget719(max),true);
    expect(PuppetPathNested671.mixedScope708(max,1),true);
    expect(PuppetPhysicsSession639(max).pathCount690,32);
    expect(PuppetPathPhysics690.withinBudget719(overflow),false);
    expect(PuppetPathNested671.mixedScope708(overflow,1),false);
    final rejected=PuppetPhysicsSession639(overflow);
    expect(rejected.pathCount690,0);expect(rejected.issues,isNotEmpty);
    expect(()=>NijiLiveRig641.validate(overflow),throwsFormatException);
    // Move one complete branch to a different ordinary root child: each
    // individual tree now fits the limit, but the model still exceeds it.
    final separated=overflow.changed(0,(r){
      final rootKids=r['children'] as List;
      final outer=rootKids.first as Map;
      final branches=outer['children'] as List;
      rootKids.add(branches.removeLast());
    });
    expect(PuppetPathNested671.mixedScope708(separated,1),true);
    expect(PuppetPhysicsSession639(separated).pathCount690,0);
    expect(()=>NijiLiveRig641.validate(separated),throwsFormatException);
  });
}
