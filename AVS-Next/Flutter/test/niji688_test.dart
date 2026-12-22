import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'niji614_test.dart' show fixture;
void main(){
  test('two static paths generate parent transport and PMDB geometry',(){
    const key=PuppetKey609(0,1,0);
    final d=key.write(key.write(fixture().wrapOuterPath671(1),1,[3,1,3,1]),2,[1,2,1,2]);
    final before=d.encode(),pose=PuppetPose606.evaluate(d,{0:(.5,0.0)});
    expect(pose.unsupported,0);expect(pose.pathCurve668[3]!.parent688,isNotNull);
    final g=PuppetAffinePlanCache664().resolve(pose,d)!.single.$2;
    expect(g.grid661![3],7);
    final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[]}])!;
    expect(ByteData.sublistView(packet.packet(1)).getUint32(0,Endian.little),0x42444d50);
    expect(d.encode(),before);
  });
}
