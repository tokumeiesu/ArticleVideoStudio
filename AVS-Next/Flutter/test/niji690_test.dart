import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_path_physics690.dart';
import 'package:avs_next/puppet_physics639.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji614_test.dart' show fixture;

void main(){
  for(final type in ['Pendulum','SpringPendulum']){
    test('$type direct Path, checkpoint and reset',(){
      final doc=PuppetPath614.switchDynamic689(fixture(),1,true).changed(1,(r)=>r['physics']=PuppetPathPhysics690.defaults(type));
      final bytes=doc.encode(),decoded=PuppetDocument.parse(bytes);
      expect(NijiLiveRig641.validate(decoded).paths,1);
      final session=PuppetPhysicsSession639(decoded);expect(session.issues,isEmpty);expect(session.pathCount690,1);
      final a=session.step({},0);expect(a.unsupported,0);
      for(var i=0;i<30;i++){expect(session.step({},1/30).unsupported,0);}
      final b=session.currentPose690({});expect(b.unsupported,0);expect(b.document.parts[2].vertices,isNot(a.document.parts[2].vertices));
      final cp=session.checkpoint650();final c=session.step({},1/30);session.restore650(cp);
      expect(session.currentPose690({}).document.parts[2].vertices,b.document.parts[2].vertices);
      expect(session.step({},1/30).document.parts[2].vertices,c.document.parts[2].vertices);
      session.reset();expect(session.step({},0).document.parts[2].vertices,a.document.parts[2].vertices);
      expect(decoded.encode(),bytes);
    });
  }
  test('degenerate paths and unsupported native stages are rejected',(){
    final doc=PuppetPath614.switchDynamic689(fixture(),1,true).changed(1,(r){r['physics']=PuppetPathPhysics690.defaults('Pendulum');r['vertices']=[0.0,0.0,0.0,0.0];});
    expect(PuppetPhysicsSession639(doc).issues,isNotEmpty);
    expect(()=>PuppetPath614.switchDynamic689(doc,1,false),throwsFormatException);
    final invalid=doc.changed(1,(r)=>r['physics_only']=true);
    expect(()=>NijiLiveRig641.validate(invalid),throwsFormatException);
  });
}
