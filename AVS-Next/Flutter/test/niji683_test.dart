import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_bone625.dart';
import 'package:avs_next/puppet_bone_refresh681.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'niji681_test.dart' show driven;
import 'niji627_test.dart' show fixture;

void main(){
  test('Inspector auto refresh updates all baked keys while retaining drivers',(){
    final (before,_)=PuppetBoneRefresh681.refresh(driven(),3,0);
    final edited=before.changed(4,(r)=>r['lockTranslation']=true);
    final next=PuppetBoneRefresh681.autoRefresh683(before,edited,3);
    const k=PuppetKey609(0,2,0);
    expect(k.offsets(before,1).any((v)=>v.abs()>1),true);
    expect(k.offsets(next,1).every((v)=>v.abs()<1e-8),true);
    expect(next.parameters[0]['bindings'][0],before.parameters[0]['bindings'][0]);
    expect(before.parts[4].raw['lockTranslation'],false);
  });
  test('Manual edits block automatic refresh without changing document',(){
    final (baked,_)=PuppetBoneRefresh681.refresh(driven(),3,0);
    final before=const PuppetKey609(0,2,0).move(baked,1,0,2,0),bytes=before.encode();
    final edited=before.changed(4,(r)=>r['lockTranslation']=true);
    expect(()=>PuppetBoneRefresh681.autoRefresh683(before,edited,3),throwsFormatException);
    expect(before.encode(),bytes);
  });
  test('Body yaw-pitch creates ten authored channels and 25 baked keys',(){
    var d=fixture().changed(4,(r)=>r['boneId']='Pelvis').changed(5,(r)=>r['boneId']='Spine');
    for(final id in ['Chest','Clavicle.L','Shin.L','Shin.R']){
      final parent=d.parts.length-1;
      d=PuppetBone625.addBone(d,parent);
      d=d.changed(d.parts.length-1,(r)=>r['boneId']=id);
    }
    final (out,n)=PuppetBoneRefresh681.standard682(d,3,'Body::Yaw-Pitch');
    expect(n,25);expect(out.parameters.last['bindings'].length,11);
    expect(out.parameters.last['is_vec2'],true);
    expect(out.parameters.first,d.parameters.first);
  });
}
