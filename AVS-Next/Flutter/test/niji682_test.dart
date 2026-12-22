import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_bone625.dart';
import 'package:avs_next/puppet_bone_refresh681.dart';
import 'package:avs_next/puppet_depth_fit682.dart';
import 'package:avs_next/puppet_depth619.dart';
import 'package:avs_next/puppet_depth_tools621.dart';
import 'package:avs_next/puppet_depth_view620.dart';
import 'package:avs_next/puppet_skin627.dart';
import 'niji627_test.dart' show fixture;

void main(){
  test('Face yaw pitch preserves existing parameters and produces 25 keys',(){
    final d=fixture().changed(4,(r)=>r['boneId']='Head');
    final (out,n)=PuppetBoneRefresh681.standard682(d,3,'Face::Yaw-Pitch');
    expect(n,25);expect(out.parameters.last['is_vec2'],true);
    expect(out.parameters.last['bindings'][1]['isSet'][0][2],false);expect(out.parameters.last['bindings'][1]['values'][0][2],closeTo(0.0,1e-9));
    expect(out.parameters.first,d.parameters.first);
    expect(PuppetBoneRefresh681.covered(out,1),isNotEmpty);
  });
  test('Body roll generates six scalar drivers and rejects duplicate template',(){
    var d=fixture().changed(4,(r)=>r['boneId']='Pelvis').changed(5,(r)=>r['boneId']='Spine');
    d=PuppetBone625.addBone(d,5);
    d=d.changed(6,(r)=>r['boneId']='Chest');
    final (out,n)=PuppetBoneRefresh681.standard682(d,3,'Body::Roll');
    expect(n,5);expect(out.parameters.last['bindings'].length,7);
    expect(out.parameters.last['bindings'][0]['values'],[[30.0],[15.0],[0.0],[-15.0],[-30.0]]);
    expect(()=>PuppetBoneRefresh681.standard682(out,3,'Body::Roll'),throwsFormatException);
  });
  test('Fit Z uses explicit depths, preserves length and child absolute rest',(){
    final d=PuppetDepth619.write(fixture(),1,[.5,.5,.5,.5]);
    final cage=PuppetDepthCage620.read(d.parts[1]);
    final points=[for(final p in cage.points)PuppetSkin627.inverse(d.parts[3].matrix,PuppetSkin627.point(d.parts[1].matrix,p))];
    final expected=PuppetDepthTools621.displayScale(points)*.5;
    final (out,n)=PuppetDepthFit682.fit(d,4);
    expect(n,1);expect(PuppetBone625.head(out.parts[4])[2],closeTo(expected,1e-9));
    expect(PuppetBone625.tail(out.parts[4])[2],closeTo(expected,1e-9));
    expect(PuppetBone625.head(out.parts[5]),PuppetBone625.head(d.parts[5]));
    expect(out.parts[5].raw['transform']['trans'][2],closeTo(-expected,1e-9));
    expect(PuppetBone625.head(d.parts[4])[2],0.0);
    expect(()=>PuppetDepthFit682.fit(fixture(),4),throwsFormatException);
  });
  test('Fit Z refuses a baked rig',(){
    final d=PuppetDepth619.write(fixture().changed(4,(r)=>r['boneId']='Head'),1,[.5,.5,.5,.5]);
    final (baked,_)=PuppetBoneRefresh681.standard682(d,3,'Face::Yaw-Pitch');
    final before=baked.encode();
    expect(()=>PuppetDepthFit682.fit(baked,3),throwsFormatException);
    expect(baked.encode(),before);
  });
}
