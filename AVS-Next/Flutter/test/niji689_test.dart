import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_physics637.dart';
import 'package:avs_next/niji_live_physics640.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji614_test.dart' show fixture;

void main(){
  test('Dynamic mode retains INP data, uses final child keys and GPU transport',(){
    const k=PuppetKey609(0,1,0);
    final base=fixture();
    final keyed=k.write(k.write(base,1,[3,4,3,4]),2,List<double>.generate(base.parts[2].vertices.length,(i)=>i.isEven?2.0:1.0));
    final dyn=PuppetPath614.switchDynamic689(keyed,1,true);
    final source=dyn.encode(),decoded=PuppetDocument.parse(source);
    expect(decoded.parts[1].raw['dynamic_deformation'],true);
    expect(decoded.tail,keyed.tail);
    expect(NijiLiveRig641.validate(decoded).paths,1);
    final pose=PuppetPose606.evaluate(decoded,{0:(.5,0.0)});
    expect(pose.unsupported,0);expect(pose.pathCurve668[2],isNotNull);
    final old=base.parts[2].vertices;
    for(var i=0;i<old.length;i+=2){expect(pose.document.parts[2].vertices[i],closeTo(old[i]+5,1e-7));expect(pose.document.parts[2].vertices[i+1],closeTo(old[i+1]+5,1e-7));}
    expect(decoded.encode(),source);
    expect(PuppetPath614.switchDynamic689(decoded,1,false).encode(),keyed.encode());
  });
  test('invalid native drivers, nested physics and welding metadata are not silently admitted',(){
    final base=fixture(),nested=base.wrapOuterPath671(1).changed(2,(r){r['dynamic_deformation']=true;r['physics']={'type':'Pendulum','restore':-1.0};});
    expect(PuppetPose606.evaluate(nested,{}).unsupported,1);
    expect(()=>NijiLiveRig641.validate(nested),throwsFormatException);
    expect(()=>PuppetPath614.switchDynamic689(nested,2,false),throwsFormatException);
    final native=base.changed(1,(r){r['dynamic_deformation']=true;r['physics']={'type':'Unsupported'};});
    expect(()=>NijiLiveRig641.validate(native),throwsFormatException);
    final weld=base.changed(2,(r)=>r['weldedLinks']=[]);
    expect(PuppetPath614.directDynamicScope689(weld,1),false);
  });
  test('existing SimplePhysics drives dynamic Path through shared live session',(){
    var doc=fixture();
    doc=const PuppetKey609(0,0,0).write(doc,1,[-12,0,-12,0]);
    doc=const PuppetKey609(0,1,0).write(doc,1,[0,0,0,0]);
    doc=const PuppetKey609(0,2,0).write(doc,1,[12,0,12,0]);
    doc=PuppetPath614.switchDynamic689(doc,1,true).addParameter608(xy:false,signed:true);
    doc=PuppetPhysics637.create(doc,0,parameter:0);
    final id=doc.parts.last.raw['uuid'];
    doc=doc.editRoot((r){(r['param'] as List)[1]['bindings']=[{'node':id,'param_name':'transform.t.x','interpolate_mode':'Linear','isSet':[[true],[true],[true]],'values':[[-30.0],[0.0],[30.0]]}];});
    NijiLiveRig641.validate(doc);final session=NijiLivePhysics640(doc);session.validate();
    session.evaluate({0:(.5,0.0),1:(.5,0.0)},0);
    final a=session.evaluate({0:(.5,0.0),1:(1.0,0.0)},33000);
    final b=session.evaluate({0:(.5,0.0),1:(1.0,0.0)},66000);
    expect(a.unsupported,0);expect(b.unsupported,0);expect(a.document.parts[2].vertices,isNot(b.document.parts[2].vertices));
  });
}
