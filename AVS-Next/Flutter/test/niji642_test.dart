import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_timeline642.dart';
import 'package:avs_next/niji_session607.dart';
import 'package:avs_next/puppet_physics637.dart';
import 'niji641_test.dart' show grid641;

PuppetDocument animated642({bool physics=false}){
  var doc=grid641();if(physics){doc=doc.addParameter608(xy:false,signed:true);doc=PuppetPhysics637.create(doc,0,parameter:0);final id=doc.parts.last.raw['uuid'];doc=doc.editRoot((r){(r['param'] as List)[1]['bindings']=[{'node':id,'param_name':'transform.t.x','interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[-30.0],[0.0],[30.0]]}];});}
  final id=doc.parameters[physics?1:0]['uuid'];return doc.editRoot((r){r['animations']={'Move':{'timestep':.1,'length':11,'additive':false,'lanes':[{'uuid':id,'target':0,'interpolation':'Linear','merge_mode':'Forced','keyframes':[{'frame':0,'value':-1.0},{'frame':10,'value':1.0}]}]}};});
}
void main(){
  test('clip timing and folder clipping',(){final c={'start':500,'duration':1000,'source_in':250,'parent':'f'},nodes=[{'id':'f','start':600,'duration':800}];expect(PuppetTimeline642.sourceSeconds(c,550,1000,nodes:nodes),isNull);expect(PuppetTimeline642.sourceSeconds(c,750,1000,nodes:nodes),.5);expect(PuppetTimeline642.sourceSeconds(c,1500,1000,nodes:nodes),isNull);});
  test('animation samples parameter units without mutating document',(){final d=animated642(),a=PuppetAnimation642.read(d,'Move'),before=d.encode();expect(a.sample(NijiSession607(d).defaults(),.5)[0]!.$1,closeTo(.5,1e-8));final t=PuppetTimeline642(d,a);expect(t.evaluate(1).document.parts[2].vertices[0],closeTo(d.parts[2].vertices[0]+3,1e-7));expect(d.encode(),before);});
  test('fixed tick physics backward seek equals fresh replay',(){final d=animated642(physics:true),a=PuppetAnimation642.read(d,'Move'),t=PuppetTimeline642(d,a);final first=t.evaluate(.8).document.parts[2].vertices;t.evaluate(.2);expect(t.evaluate(.8).document.parts[2].vertices,first);expect(PuppetTimeline642(d,a).evaluate(.8).document.parts[2].vertices,first);expect(t.evaluate(11).unsupported,0);});
  test('unsupported additive animation is not substituted',(){final d=animated642().editRoot((r){r['animations']['Move']['additive']=true;});expect(()=>PuppetAnimation642.read(d,'Move'),throwsFormatException);});
}
