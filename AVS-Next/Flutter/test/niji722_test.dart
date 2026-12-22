import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'niji614_test.dart' show fixture;

void main(){
  test('three static paths retain the last three controls and admit the PMDB extension',(){
    const key=PuppetKey609(0,1,0);
    final d=key.write(key.write(key.write(fixture().wrapOuterPath671(1).wrapOuterPath671(1),1,[3,1,3,1]),2,[1,2,1,2]),3,[2,1,2,1]);
    final before=d.encode(),pose=PuppetPose606.evaluate(d,{0:(.5,0.0)});
    expect(pose.unsupported,0);
    expect(pose.pathCurve668[4]!.parent688!.parent688,isNotNull);
    final g=PuppetAffinePlanCache664().resolve(pose,d)!.single.$2;
    expect(g.grid661![3],7);
    expect(g.grid661![13],2);
    final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[]}])!;
    expect(ByteData.sublistView(packet.packet(1)).getUint32(0,Endian.little),0x42444d50);
    expect(d.encode(),before);
  });
  test('four static paths retain only a bounded last-three GPU chain',(){
    const key=PuppetKey609(0,1,0);
    var d=fixture().wrapOuterPath671(1).wrapOuterPath671(1).wrapOuterPath671(1);
    for(var i=1;i<=4;i++){d=key.write(d,i,[1,2,1,2]);}
    final pose=PuppetPose606.evaluate(d,{0:(.5,0.0)});
    expect(pose.unsupported,0);
    final c=pose.pathCurve668[5]!;
    expect(c.parent688!.parent688,isNotNull);
    expect(c.parent688!.parent688!.parent688,isNull);
  });
}
