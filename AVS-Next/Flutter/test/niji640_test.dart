import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_physics637.dart';
import 'package:avs_next/niji_live_physics640.dart';
import 'package:avs_next/niji_session607.dart';

PuppetDocument fixture640(){
  final base=PuppetDocument.empty('live physics').appendImage(0,'Hair',Uint8List.fromList([137,80,78,71,13,10,26,10]),20,100);
  final rig=PuppetPhysics637.autoRotate(base,1).addParameter608(xy:false,signed:true);
  final driver=rig.parts.firstWhere((p)=>p.raw['type']=='SimplePhysics');
  return rig.editRoot((r){(r['param'] as List)[1]['bindings']=[{'node':driver.raw['uuid'],'param_name':'transform.t.x','interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[-30.0],[0.0],[30.0]]}];});
}
void main(){
  test('clock first frame, late frame, discontinuity and rollback',(){
    expect(NijiLivePhysics640.delta(null,100),0);
    expect(NijiLivePhysics640.delta(100,33100),closeTo(.033,1e-12));
    expect(NijiLivePhysics640.delta(0,200000),.05);
    expect(NijiLivePhysics640.delta(0,250001),0);
    expect(NijiLivePhysics640.delta(100,99),0);
  });
  test('real driver continues changing when the input pose is unchanged',(){
    final doc=fixture640(),original=doc.encode(),s=NijiLivePhysics640(doc),other=NijiLivePhysics640(doc);
    final input=NijiSession607(doc).defaults();s.validate();other.validate();expect(s.activeCount,1);expect(s.drivenParameters,{0});
    s.evaluate(input,0);other.evaluate(input,0);
    final moved={...input,1:(1.0,0.0)};
    final a=s.evaluate(moved,33000),first=s.session.outputs[0]!.$1;
    final b=s.evaluate(moved,66000),second=s.session.outputs[0]!.$1;
    expect(first,isNot(closeTo(.5,1e-5)));expect(second,isNot(closeTo(first,1e-5)));
    expect(a.document.parts[1].worldVertices,isNot(b.document.parts[1].worldVertices));
    expect(other.session.outputs[0]!.$1,closeTo(.5,1e-9));expect(doc.encode(),original);
    s.evaluate(moved,500000);expect(s.session.outputs[0]!.$1,closeTo(.5,1e-9));
    s.reset();expect(s.session.outputs,isEmpty);
  });
  test('cycles and malformed drivers fail validation rather than silently streaming rest',(){
    final doc=fixture640(),driver=doc.parts.firstWhere((p)=>p.raw['type']=='SimplePhysics');
    final cyclic=doc.editRoot((r){((r['param'] as List)[0]['bindings'] as List).add({'node':driver.raw['uuid'],'param_name':'transform.t.x','interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[-10.0],[0.0],[10.0]]});});
    expect(()=>NijiLivePhysics640(cyclic).validate(),throwsFormatException);
    final singular=doc.changed(driver.index,(r)=>r['transform']['scale']=[0.0,1.0]);
    final s=NijiLivePhysics640(singular);s.validate();expect(()=>s.evaluate(NijiSession607(singular).defaults(),0),throwsFormatException);
  });
  test('no-driver model retains normal pose path and no continuous work',(){
    final doc=PuppetDocument.empty('static'),s=NijiLivePhysics640(doc);s.validate();expect(s.continuous,false);expect(s.evaluate({},0).document,doc);
  });
}
