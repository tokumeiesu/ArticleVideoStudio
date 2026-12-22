import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_physics637.dart';
import 'package:avs_next/puppet_physics638.dart';
PuppetDocument fixture()=>PuppetDocument.empty('multi').appendImage(0,'Hair',Uint8List.fromList([137,80,78,71,13,10,26,10]),20,100).addParameter608(xy:false,signed:true).addParameter608(xy:false,signed:true).addParameter608(xy:false,signed:true);
PuppetDocument rootMotion(PuppetDocument doc,int param)=>doc.editRoot((r){(r['param'] as List)[param]['bindings']=[{'node':doc.parts[0].raw['uuid'],'param_name':'transform.t.x','interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[-50.0],[0.0],[50.0]]}];});
void main(){
  test('two independent drivers follow the same moving parent; no saved keys change',(){final original=rootMotion(fixture(),2);final a=PuppetPhysics637.create(original,0,parameter:0),doc=PuppetPhysics637.create(a,0,parameter:1,spring:true);final bytes=doc.encode(),s=PuppetPhysicsSession638(doc);expect(s.activeCount,2);s.step({2:(.5,0.0)},0);expect(s.outputs.length,2);for(var i=0;i<5;i++)s.step({2:(1.0,0.0)},1/60);expect(s.outputs[0]!.$1,isNot(closeTo(.5,1e-6)));expect(doc.encode(),bytes);s.reset();s.step({2:(1.0,0.0)},0);expect(s.outputs[0]!.$1,closeTo(.5,1e-9));});
  test('duplicate target, feedback and disabled nodes do not silently overwrite',(){final a=PuppetPhysics637.create(fixture(),0,parameter:0),b=PuppetPhysics637.create(a,0,parameter:0);final conflict=PuppetPhysicsSession638(b);expect(conflict.activeCount,0);expect(conflict.issues.length,2);final disabled=b.changed(b.parts.last.index,(r)=>r['enabled']=false);expect(PuppetPhysicsSession638(disabled).activeCount,1);final feedback=PuppetPhysicsSession638(rootMotion(a,0));expect(feedback.activeCount,0);expect(feedback.issues.single,contains('アンカー依存'));});
  test('world vector inverse ignores translation and rejects singular matrices',(){expect(PuppetPhysicsSession638.localVector([0,2,-3,0,150,300],-12,6),(3.0,4.0));expect(()=>PuppetPhysicsSession638.localVector([0,0,0,1,0,0],1,1),throwsFormatException);});
  test('local-only anchor uses posed local translation',(){final a=PuppetPhysics637.create(fixture(),0,parameter:0),b=a.changed(0,(r)=>r['transform']['trans']=[100.0,200.0,0.0]),doc=b.changed(b.parts.last.index,(r)=>r['transform']['trans']=[3.0,4.0,0.0]);expect(PuppetPhysicsSession638.anchor(doc.parts.last,false),(103.0,204.0));expect(PuppetPhysicsSession638.anchor(doc.parts.last,true),(3.0,4.0));});
}
