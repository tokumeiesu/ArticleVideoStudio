import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_welding673.dart';
import 'package:avs_next/puppet_weld_gpu694.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'niji641_test.dart' as live;
import 'niji673_test.dart' as fixtures;
void main(){
  test('dense coarse seam emits PMDC while retaining canonical CPU pose',(){
    var d=live.base641().appendImage(0,'Other',fixtures.png,20,40);
    d=d.changed(1,(r)=>(r['mesh'] as Map)['verts']=[0.0,0.0,2.0,0.0,10.0,10.0,10.0,20.0]);
    d=d.changed(2,(r)=>(r['mesh'] as Map)['verts']=[1.0,1.0,20.0,0.0,20.0,10.0,20.0,20.0]);
    d=PuppetWelding673.change(PuppetWelding673.add(d,1,2),1,weight:.25);
    final before=d.encode(),pose=PuppetPose606.evaluate(d,{});
    expect(pose.unsupported,0);expect(pose.document.parts[2].vertices.take(2),[1.0,.5]);
    expect(pose.weldTerms694[2]!.length,2);
    final plan=PuppetAffinePlanCache664().resolve(pose,d)!;
    expect(plan.length,2);for(final p in plan){expect(p.$2.grid661![3],8);expect(p.$2.lattice663!.length,144);}
    final packet=PuppetAffinePacket659.encode(320,180,[for(final p in plan){'texture':1,'blend':p.$4,'geometry':p.$2,'masks':<Map<String,dynamic>>[]}])!;
    expect(ByteData.sublistView(packet.packet(1)).getUint32(0,Endian.little),0x43444d50);
    expect(d.encode(),before);
  });
  test('over-capacity or inconsistent candidate does not replace CPU geometry',(){
    final d=live.base641(),p=d.parts[1],uv=puppetNumbers(p.mesh!['uvs']);
    expect(PuppetWeldGpu694.build(p,p,List<PuppetWeldTerm694>.filled(161,(0,0.0,0.0,.5)),uv,p.indices,0,0,1,1),isNull);
    expect(PuppetWeldGpu694.build(p,p,[(0,100.0,100.0,1.0)],uv,p.indices,0,0,1,1),isNull);
  });
}
