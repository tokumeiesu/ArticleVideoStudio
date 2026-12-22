import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'niji631_test.dart' show fixture631,key,shift;
void main(){
  for(final dynamicParent in [false,true]){
    test('three cages retain independent offsets and encode PMDA ($dynamicParent)',(){
      final a=PuppetGridDeformer612.wrapOuter631(PuppetGridDeformer612.wrapOuter631(fixture631(),1,1),1,1).changed(1,(r)=>r['dynamic']=dynamicParent).changed(2,(r)=>r['dynamic']=dynamicParent);
      final d=key.write(key.write(key.write(a,1,shift(1)),2,shift(2)),3,shift(3));
      final p=PuppetPose606.evaluate(d,{0:(.5,0.0)});
      expect(p.unsupported,0);expect(p.gridOffsets631[3],shift(6));
      final g=PuppetAffinePlanCache664().resolve(p,d)!.single.$2;
      expect(g.grid661![3],6);expect(g.lattice663!.length,144);
      final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[]}])!;
      expect(ByteData.sublistView(packet.packet(1)).getUint32(0,Endian.little),0x41444d50);
    });
  }
}
