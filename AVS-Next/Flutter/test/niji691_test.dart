import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_path_physics690.dart';
import 'package:avs_next/puppet_physics639.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji614_test.dart' show fixture;

void main(){
  for(final type in ['Pendulum','SpringPendulum']){
    test('$type physics-only preserves baked keys and checkpoint pose',(){
      const key=PuppetKey609(0,1,0);
      final base=fixture();
      final keyed=key.write(key.write(base,1,[3,4,3,4]),2,List<double>.generate(base.parts[2].vertices.length,(i)=>i.isEven?3.0:4.0));
      final doc=PuppetPath614.switchDynamic689(keyed,1,true).changed(1,(r){r['physics']=PuppetPathPhysics690.defaults(type);r['physics_only']=true;});
      final bytes=doc.encode(),decoded=PuppetDocument.parse(bytes);
      expect(NijiLiveRig641.validate(decoded).paths,1);
      final input={0:(.5,0.0)};
      final expected=List<double>.generate(base.parts[2].vertices.length,(i)=>base.parts[2].vertices[i]+(i.isEven?3:4));
      Matcher atRest(List<double> vertices)=>pairwiseCompare<double,double>(vertices,(a,b)=>(a-b).abs()<1e-9,'matches rest coordinates');
      final plain=PuppetPose606.evaluate(decoded,input);
      expect(plain.unsupported,0);expect(plain.document.parts[2].vertices,atRest(expected));
      final session=PuppetPhysicsSession639(decoded);expect(session.issues,isEmpty);
      expect(session.step(input,0).document.parts[2].vertices,atRest(expected));
      for(var i=0;i<30;i++){expect(session.step(input,1/30).unsupported,0);}
      final pose=session.currentPose690(input);expect(pose.unsupported,0);expect(pose.document.parts[2].vertices,isNot(atRest(expected)));
      final cp=session.checkpoint650(),after=session.step(input,1/30);session.restore650(cp);
      expect(session.currentPose690(input).document.parts[2].vertices,pose.document.parts[2].vertices);
      expect(session.step(input,1/30).document.parts[2].vertices,after.document.parts[2].vertices);
      session.reset();expect(session.currentPose690(input).document.parts[2].vertices,atRest(expected));
      expect(decoded.encode(),bytes);
    });
  }
  test('physics-only without driver or with static mode is not admitted',(){
    final a=fixture().changed(1,(r)=>r['physics_only']=true);
    expect(PuppetPose606.evaluate(a,{}).unsupported,1);
    expect(()=>NijiLiveRig641.validate(a),throwsFormatException);
    final b=a.changed(1,(r)=>r['physics']=PuppetPathPhysics690.defaults('Pendulum'));
    expect(()=>NijiLiveRig641.validate(b),throwsFormatException);
  });
}
