import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_path_nested671.dart';
import 'package:avs_next/puppet_path_physics690.dart';
import 'package:avs_next/puppet_physics639.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji708_test.dart' show mixed708;
import 'niji719_test.dart' show branches719;

void main(){
  const key=PuppetKey609(0,1,0);
  test('three levels: pre first, then parent post before child post',(){
    var doc=mixed708(false).wrapOuterPath671(1);
    doc=PuppetPath614.switchDynamic689(doc,1,true);
    doc=key.write(doc,1,[2,0,2,0]);
    final saved=doc.encode(),pose=PuppetPose606.evaluate(doc,{0:(.5,0.0)});
    expect(PuppetPathNested671.mixedScope708(doc,3),true);
    expect(NijiLiveRig641.validate(doc).paths,3);
    expect(pose.unsupported,0);expect(pose.pathOffsets671.keys,unorderedEquals([1,2,3]));
    final leaf=doc.parts[4],after=pose.document.parts[4],path=doc.parts[3];
    for(var i=0;i<leaf.vertices.length;i+=2){
      final a=PuppetPath614.into(leaf.matrix,path.matrix,Offset(leaf.vertices[i],leaf.vertices[i+1]));
      final b=PuppetPath614.into(after.matrix,path.matrix,Offset(after.vertices[i],after.vertices[i+1]));
      expect(b.dx,closeTo(-a.dy-4,1e-6));expect(b.dy,closeTo(a.dx+5,1e-6));
    }
    expect(pose.pathCurve668[4],isNotNull);expect(pose.pathCurve668[4]!.parent688,isNull);
    expect(doc.encode(),saved);
  });
  test('multiple deep drivers once per tree and no partial invalid patches',(){
    var doc=branches719(2).wrapOuterPath671(1);
    doc=PuppetPath614.switchDynamic689(doc,1,true).changed(1,(r)=>r['physics']=PuppetPathPhysics690.defaults('Pendulum'));
    final calls=<int,int>{};
    final pose=PuppetPose606.evaluate(doc,{},pathPhysics690:(p,d){
      calls[p.index]=(calls[p.index]??0)+1;
      final x=p.index.toDouble();return [x,0.0,x,0.0];
    });
    expect(calls,{1:1,3:1,5:1});expect(pose.unsupported,0);
    for(final (index,dx) in [(4,4.0),(6,6.0)]){
      final before=doc.parts[index].vertices,after=pose.document.parts[index].vertices;
      for(var i=0;i<before.length;i+=2){expect(after[i],closeTo(before[i]+dx,1e-6));expect(after[i+1],closeTo(before[i+1],1e-6));}
    }
    final rejected=PuppetPose606.evaluate(doc,{},pathPhysics690:(p,d)=>p.index==5?[double.nan]:[1,0,1,0]);
    expect(rejected.unsupported,1);expect(rejected.pathOffsets671,isEmpty);
    for(final index in [4,6]){expect(rejected.document.parts[index].vertices,doc.parts[index].vertices);}
    final session=PuppetPhysicsSession639(PuppetDocument.parse(doc.encode()));
    expect(session.issues,isEmpty);expect(session.pathCount690,3);
    expect(session.step({},0).unsupported,0);
    expect(session.checkpoint650().pathStates690.keys,unorderedEquals([1,3,5]));
  });
  test('seven Path levels plus Part, rejects eighth Path and unsupported mode',(){
    var doc=mixed708(false);
    for(var i=2;i<7;i++){doc=doc.wrapOuterPath671(1);}
    expect(PuppetPathNested671.mixedScope708(doc,7),true);
    expect(NijiLiveRig641.validate(doc).paths,7);
    expect(PuppetPose606.evaluate(doc,{0:(.5,0.0)}).unsupported,0);
    expect(()=>doc.wrapOuterPath671(1),throwsFormatException);
    final bad=doc.changed(7,(r)=>r['physics_only']=true);
    expect(PuppetPathNested671.mixedScope708(bad,1),false);
  });
}
