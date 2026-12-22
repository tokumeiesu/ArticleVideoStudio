import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
void main(){
 test('dynamic samples displaced child but static samples original',(){
  final a=PuppetDocument.empty('test').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20).wrapGrid613(1,1).addParameter608(xy:false,signed:true);
  const key=PuppetKey609(0,1,0);
  final b=key.write(key.write(a,1,[0,0,10,0,0,0,10,0]),2,[2,0,2,0,2,0,2,0]);
  final c=b.changed(1,(r)=>r['dynamic']=true);
  final staticPose=PuppetPose606.evaluate(b,{0:(.5,0.0)}),dynamicPose=PuppetPose606.evaluate(c,{0:(.5,0.0)});
  expect(staticPose.unsupported,0);expect(dynamicPose.unsupported,0);
  expect(staticPose.document.parts[2].vertices[0],closeTo(-3,1e-8));expect(dynamicPose.document.parts[2].vertices[0],closeTo(-1,1e-8));
  expect(c.parts[2].vertices,a.parts[2].vertices);expect(c.tail,a.tail);
 });
 test('unsafe hierarchy rejected',(){final a=PuppetDocument.empty('test').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20).wrapGrid613(1,1);expect(PuppetGridDeformer612.directScope617(a,1),true);expect(PuppetGridDeformer612.directScope617(a.changed(2,(r)=>r['lockToRoot']=true),1),false);});
}
