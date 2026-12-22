import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_bone_refresh681.dart';
import 'package:avs_next/puppet_skin628.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji627_test.dart' show fixture;

PuppetDocument driven({bool sparse=false}){
  final d=fixture(),id=d.parts[4].raw['uuid'];
  return d.editRoot((r){(r['param'] as List)[0]['bindings']=[{'node':id,'param_name':'transform.t.x','interpolate_mode':'Linear','isSet':[[true],[true],[!sparse]],'values':[[-10.0],[0.0],[10.0]]}];});
}
void main(){
  test('refresh retains authored drivers and renders all keys from baked targets',(){
    final d=driven(),id=d.parts[4].raw['uuid'] as int,before=d.encode();
    final (out,count)=PuppetBoneRefresh681.refresh(d,3,0);
    expect(count,3);expect(out.parameters[0]['bindings'][0],d.parameters[0]['bindings'][0]);expect(d.encode(),before);
    expect(const PuppetKey609(0,2,0).offsets(out,1),PuppetSkin628.offsets(d,3,1,{id:const SkinPose628(translation:SkinVec628(10,0,0))}));
    expect(PuppetBoneRefresh681.covered(out,0),{id});expect(NijiLiveRig641.validate(out).bones,2);
    expect(PuppetPose606.evaluate(out,{0:(1.0,0.0)}).unsupported,0);
  });
  test('sparse driver resolves, sparse baked target is rejected',(){
    final sparse=driven(sparse:true),before=sparse.encode();
    final (resolved,_)=PuppetBoneRefresh681.refresh(sparse,3,0);expect(resolved.parameters[0]['bindings'][0],sparse.parameters[0]['bindings'][0]);expect(sparse.encode(),before);
    final (out,_)=PuppetBoneRefresh681.refresh(driven(),3,0);
    final incomplete=const PuppetKey609(0,2,0).write(out,1,List<double>.filled(8,0),unset:true);
    expect(PuppetBoneRefresh681.covered(incomplete,0),isEmpty);expect(()=>NijiLiveRig641.validate(incomplete),throwsFormatException);
  });
  test('standard face roll creates driver plus complete deform grid',()async{
    final d=fixture().changed(4,(r)=>r['boneId']='Neck');
    final (out,n)=await PuppetBoneRefresh681.addFaceRoll(d,3);
    expect(n,5);expect(out.parameters.last['name'],'Face::Roll');final b=out.parameters.last['bindings'][0];expect(b['isSet'],[[true],[false],[true],[false],[true]]);expect(b['values'][1][0],closeTo(-0.41800633/2,1e-9));expect(b['values'][3][0],closeTo(0.41887903/2,1e-9));
    expect(out.parameters[0],d.parameters[0]);expect(PuppetBoneRefresh681.covered(out,1),isNotEmpty);
    await expectLater(PuppetBoneRefresh681.addFaceRoll(out,3),throwsFormatException);
  });
}
