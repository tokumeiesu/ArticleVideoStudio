import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_skin628.dart';
import 'package:avs_next/puppet_skin_batch630.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_bone626.dart';
import 'niji627_test.dart' show fixture;

void main(){
  test('signed endpoints, independent axis mix, rest and missing directions',(){
    final endpoints={0:{1:const SkinPose628(rotation:SkinVec628(-.2,0,0))},1:{1:const SkinPose628(rotation:SkinVec628(.7,0,0))},3:{1:const SkinPose628(translation:SkinVec628(0,12,0)),2:const SkinPose628(rotation:SkinVec628(0,.4,0))}};
    final a=PuppetSkinBatch630.poseAt(-.5,.25,endpoints);
    expect(a[1]!.rotation.x,closeTo(-.1,1e-12));expect(a[1]!.translation.y,3);expect(a[2]!.rotation.y,closeTo(.1,1e-12));
    expect(PuppetSkinBatch630.poseAt(1,0,endpoints)[1]!.rotation.x,.7);
    expect(PuppetSkinBatch630.poseAt(0,-1,endpoints)[1]!.rotation.length,0);
  });
  test('all signed 1D keys equal direct spatial skin; preserve authored keys and metadata',(){
    final a=fixture(),id=a.parts[4].raw['uuid'] as int;
    const old=PuppetKey609(0,0,0),middle=PuppetKey609(0,1,0),last=PuppetKey609(0,2,0);
    final before=old.write(a,1,List<double>.filled(8,2));
    final endpoints={1:{id:const SkinPose628(translation:SkinVec628(12,3,0))}};
    final (out,written,kept)=PuppetSkinBatch630.write(before,0,3,1,endpoints);
    expect((written,kept),(2,1));expect(old.offsets(out,1),old.offsets(before,1));
    expect(middle.offsets(out,1).every((v)=>v.abs()<1e-8),true);
    expect(last.offsets(out,1),PuppetSkin628.offsets(before,3,1,endpoints[1]!));
    expect(PuppetKey609(0,2,0).binding(before,1)!['isSet'][2][0],false);
    expect(PuppetDocument.parse(out.encode()).parts[3].raw,before.parts[3].raw);expect(out.tail,before.tail);
    final (unchanged,n,k)=PuppetSkinBatch630.write(out,0,3,1,endpoints);expect(identical(unchanged,out),true);expect((n,k),(0,3));
  });
  test('2D corners combine both poses and replacement explicit',(){
    final a=fixture().addParameter608(xy:true,signed:true),id=a.parts[4].raw['uuid'] as int;
    final endpoints={1:{id:const SkinPose628(translation:SkinVec628(10,0,0))},3:{id:const SkinPose628(translation:SkinVec628(0,20,0))}};
    final before=const PuppetKey609(1,2,2).write(a,1,List<double>.filled(8,7));
    final (out,w,k)=PuppetSkinBatch630.write(before,1,3,1,endpoints,replace:true);expect((w,k),(9,0));
    expect(const PuppetKey609(1,2,2).offsets(out,1),PuppetSkin628.offsets(before,3,1,PuppetSkinBatch630.poseAt(1,1,endpoints)));
    expect(const PuppetKey609(1,2,0).offsets(out,1),PuppetSkin628.offsets(before,3,1,endpoints[1]!));
    expect(before.parameters[0],out.parameters[0]);
  });
  test('unsupported source rotation rejected without partial write',(){
    final a=fixture(),id=a.parts[4].raw['uuid'] as int;
    final b=PuppetBone626.editSource(a,3,1,id,'rotation',.5),before=b.encode();
    expect(()=>PuppetSkinBatch630.write(b,0,3,1,{1:{id:const SkinPose628()}}),throwsFormatException);expect(b.encode(),before);
  });
}
