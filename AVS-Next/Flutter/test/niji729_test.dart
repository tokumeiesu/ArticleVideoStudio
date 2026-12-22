import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_path_edit728.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_path_physics690.dart';
import 'niji614_test.dart' show fixture;
void main(){
  test('draft evaluation moves child without changing authored document',(){
    final doc=fixture(),key=const PuppetKey609(0,1,0),points=PuppetPath614.read(doc.parts[1]).points;
    final before=doc.encode();
    final draft=PuppetPathEdit728.transform(doc,key,1,points,points.map((p)=>p+const Offset(3,4)).toList());
    final pose=PuppetPose606.evaluate(draft,{0:key.position(doc)});
    expect(pose.unsupported,0);
    final a=doc.parts[2].vertices,b=pose.document.parts[2].vertices;
    for(var i=0;i<a.length;i+=2){expect(b[i],closeTo(a[i]+3,1e-7));expect(b[i+1],closeTo(a[i+1]+4,1e-7));}
    expect(doc.encode(),before);
  });
  test('invalid step restores driver checkpoint',(){
    final part=fixture().parts[1];
    final spec=PuppetPathPhysics690('SpringPendulum',.3,300,9.8,.01,.2,10,0,const Offset(0,1e30));
    final motion=PuppetPathMotion690(spec,[Offset.zero,const Offset(0,10)]);
    motion.step(part,[0,0,0,0],.01);final before=motion.checkpoint();
    expect(()=>motion.step(part,[1,0,0,0],.01),throwsFormatException);
    final after=motion.checkpoint();expect(after.$1,before.$1);expect(after.$2,before.$2);expect(after.$3,before.$3);expect(after.$4,before.$4);expect(after.$5,before.$5);
  });
}
