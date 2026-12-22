import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path_bake692.dart';
import 'package:avs_next/puppet_path_nested671.dart';
import 'package:avs_next/puppet_path_physics690.dart';
import 'package:avs_next/puppet_physics639.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji719_test.dart' show branches719;
import 'niji708_test.dart' show mixed708;

void main(){
  const key=PuppetKey609(0,1,0);
  const input={0:(.5,0.0)};
  for(final outer in [false,true]){
    test('mixed bake keeps driver keys and avoids double deformation, outer=$outer',(){
      final driver=outer?1:2,staticPath=outer?2:1;
      final doc=mixed708(outer).changed(driver,(r)=>r['physics']=PuppetPathPhysics690.defaults('Pendulum'));
      final bytes=doc.encode(),original=PuppetPose606.evaluate(doc,input);
      final (baked,error)=PuppetPathBake692.bake(doc,1,physics721:true);
      expect(error.isFinite,true);expect(baked.parts[driver].raw['physics_only'],true);
      expect(key.binding(baked,driver),key.binding(doc,driver));
      expect(key.binding(baked,staticPath),isNull);
      expect(key.binding(baked,3),isNotNull);
      expect(NijiLiveRig641.validate(baked).paths,2);
      expect(PuppetPathBake692.allowed(baked,1,physics721:true),false);
      final plain=PuppetPose606.evaluate(baked,input);
      expect(plain.unsupported,0);
      for(var i=0;i<plain.document.parts[3].vertices.length;i++){
        expect(plain.document.parts[3].vertices[i],closeTo(original.document.parts[3].vertices[i],1e-7));
      }
      expect(plain.pathCurve668,isEmpty);
      final driven=PuppetPose606.evaluate(baked,input,pathPhysics690:(p,d){
        expect(p.index,driver);expect(d,key.offsets(doc,driver));return [1,2,1,2];
      });
      expect(driven.unsupported,0);
      for(var i=0;i<plain.document.parts[3].vertices.length;i++){
        expect(driven.document.parts[3].vertices[i],closeTo(plain.document.parts[3].vertices[i]+(i.isEven?1:2),1e-6));
      }
      expect(doc.encode(),bytes);
    });
  }
  test('multi-driver deep bake preserves keys, checkpoints and serialized pose',(){
    final doc=branches719(2).wrapOuterPath671(1);
    final (baked,_)=PuppetPathBake692.bake(doc,1,physics721:true);
    final parsed=PuppetDocument.parse(baked.encode());
    expect(parsed.parts[3].raw['physics_only'],true);expect(parsed.parts[5].raw['physics_only'],true);
    final session=PuppetPhysicsSession639(parsed);expect(session.issues,isEmpty);
    expect(session.pathCount690,2);expect(session.step(input,0).unsupported,0);
    final cp=session.checkpoint650(),next=session.step(input,1/60);
    session.restore650(cp);final replay=session.step(input,1/60);
    for(final i in [4,6]){expect(replay.document.parts[i].vertices,next.document.parts[i].vertices);}
    session.reset();expect(session.currentPose690(input).unsupported,0);
  });
  test('reject unsupported bake or invalid physics only without mutation',(){
    final doc=branches719(1),bad=doc.changed(2,(r)=>r.remove('physics')).changed(2,(r)=>r['physics_only']=true);
    expect(PuppetPathNested671.mixedScope708(bad,1),false);
    expect(PuppetPose606.evaluate(bad,input).unsupported,1);
    final multi=const PuppetKey609(1,1,0).write(doc.addParameter608(xy:false,signed:true),2,[1,0,1,0]);
    final bytes=multi.encode();expect(PuppetPathBake692.allowed(multi,1,physics721:true),false);
    expect(()=>PuppetPathBake692.bake(multi,1,physics721:true),throwsFormatException);expect(multi.encode(),bytes);
  });
}
