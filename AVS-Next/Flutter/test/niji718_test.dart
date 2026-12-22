import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path_nested671.dart';
import 'package:avs_next/puppet_path_physics690.dart';
import 'package:avs_next/puppet_physics639.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji708_test.dart' show mixed708;

void main(){
  for(final outer in [false,true]){
    for(final type in ['Pendulum','SpringPendulum']){
      test('mixed $type outer=$outer advances without keys, restores and resets',(){
        final index=outer?1:2;
        final doc=mixed708(outer).changed(index,(r)=>r['physics']=PuppetPathPhysics690.defaults(type));
        final saved=doc.encode(),parsed=PuppetDocument.parse(saved);
        expect(NijiLiveRig641.validate(parsed).paths,2);
        final session=PuppetPhysicsSession639(parsed);
        expect(session.issues,isEmpty);expect(session.pathCount690,1);
        final initial=session.step({},0);
        expect(initial.unsupported,0);
        for(var i=0;i<30;i++){expect(session.step({},1/30).unsupported,0);}
        final before=session.currentPose690({});
        expect(before.document.parts[3].vertices,isNot(initial.document.parts[3].vertices));
        expect(before.pathOffsets671[index],isNotNull);
        final cp=session.checkpoint650(),after=session.step({},1/30);
        session.restore650(cp);
        expect(session.currentPose690({}).document.parts[3].vertices,before.document.parts[3].vertices);
        expect(session.step({},1/30).document.parts[3].vertices,after.document.parts[3].vertices);
        session.reset();expect(session.step({},0).document.parts[3].vertices,initial.document.parts[3].vertices);
        expect(parsed.encode(),saved);
      });
    }
  }
  test('one callback for multiple leaves and atomic rejection of invalid output',(){
    final doc=mixed708(false).appendImage(2,'second',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20).changed(2,(r)=>r['physics']=PuppetPathPhysics690.defaults('Pendulum'));
    var calls=0;
    final pose=PuppetPose606.evaluate(doc,{},pathPhysics690:(part,delta){calls++;expect(part.index,2);return [0,3,0,3];});
    expect(calls,1);expect(pose.unsupported,0);expect(pose.pathCurve668.keys,containsAll([3,4]));
    final failed=PuppetPose606.evaluate(doc,{},pathPhysics690:(part,delta)=>[double.nan]);
    expect(failed.unsupported,1);expect(failed.document.parts[3].vertices,doc.parts[3].vertices);expect(failed.document.parts[4].vertices,doc.parts[4].vertices);
  });
  test('driverless mixed physics-only and degenerate driver remain unsupported',(){
    final doc=mixed708(false).changed(2,(r)=>r['physics']=PuppetPathPhysics690.defaults('Pendulum'));
    for(final invalid in [doc.changed(2,(r){r['physics_only']=true;r.remove('physics');}),doc.changed(2,(r)=>r['vertices']=[0,0,0,0])]){
      expect(PuppetPathNested671.mixedScope708(invalid,1),false);
      expect(()=>NijiLiveRig641.validate(invalid),throwsFormatException);
      final session=PuppetPhysicsSession639(invalid);
      expect(session.pathCount690,0);
      if(invalid.parts[2].raw.containsKey('physics'))expect(session.issues,isNotEmpty);
      expect(session.step({},0).unsupported,greaterThan(0));
    }
  });
}
