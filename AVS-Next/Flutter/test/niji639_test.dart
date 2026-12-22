import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_physics637.dart';
import 'package:avs_next/puppet_physics639.dart';

PuppetDocument fixture(){
  var doc=PuppetDocument.empty('chain');
  for(var i=0;i<3;i++){doc=doc.addParameter608(xy:false,signed:true);}
  for(var i=0;i<3;i++){doc=PuppetPhysics637.create(doc,0,parameter:i);}
  return doc;
}
PuppetDocument bindRotation(PuppetDocument doc,int producer,int consumer)=>doc.editRoot((r){
  final target=doc.parts.firstWhere((p)=>p.raw['param']==doc.parameters[consumer]['uuid']);
  (r['param'] as List)[producer]['bindings']=[{'node':target.raw['uuid'],'param_name':'transform.r.z','interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[-math.pi],[0.0],[math.pi]]}];
});
void main(){
  test('stable layers, diamond, missing producer and cycles',(){
    final a=PuppetPhysicsSchedule639({3:{1,2},2:{0},1:{0},0:{},4:{4},5:{4},6:{99}});
    expect(a.layers,[[0],[1,2],[3]]);expect(a.blocked,{4,5,6});
  });
  test('actual driver pose flows to downstream within one step',(){
    var doc=bindRotation(fixture(),0,1);
    final first=doc.parts.firstWhere((p)=>p.raw['param']==doc.parameters[0]['uuid']);
    doc=doc.changed(first.index,(r)=>r['transform']['rot']=[0.0,0.0,math.pi/2]);
    final before=doc.encode(),s=PuppetPhysicsSession639(doc);
    expect(s.schedule.layers,[[0,2],[1]]);
    s.step({},0);expect(s.outputs[0]!.$1,closeTo(.25,1e-9));expect(s.outputs[1]!.$1,closeTo(.75,1e-9));
    expect(doc.encode(),before);s.reset();expect(s.outputs,isEmpty);
  });
  test('cycle blocks both drivers, independent one remains',(){
    final doc=bindRotation(bindRotation(fixture(),0,1),1,0),s=PuppetPhysicsSession639(doc);
    expect(s.activeCount,1);expect(s.schedule.blocked,{0,1});s.step({},0);expect(s.outputs.keys,[2]);
  });
  test('runtime singular upstream blocks consumer but not independent branch',(){
    var doc=bindRotation(fixture(),0,1);
    final first=doc.parts.firstWhere((p)=>p.raw['param']==doc.parameters[0]['uuid']);
    doc=doc.changed(first.index,(r)=>r['transform']['scale']=[0.0,1.0]);
    final s=PuppetPhysicsSession639(doc);s.step({},0);expect(s.outputs.keys,[2]);expect(s.runtimeIssues.length,2);
  });
}
