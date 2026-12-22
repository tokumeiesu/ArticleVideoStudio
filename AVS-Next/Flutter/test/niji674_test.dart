import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_viewport670.dart';
import 'niji631_test.dart' show fixture631,key,shift;
void main(){
  for(final dynamicParent in [false,true]){
    test('two cages use PMD9 with separate offsets (dynamic=$dynamicParent)',(){
      final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1).changed(1,(r)=>r['dynamic']=dynamicParent);
      final d=key.write(key.write(a,1,shift(1)),2,shift(2));
      final p=PuppetPose606.evaluate(d,{0:(.5,0.0)});expect(p.unsupported,0);expect(p.nestedOwn674[1],shift(1));expect(p.nestedOwn674[2],shift(2));
      final g=PuppetAffinePlanCache664().resolve(p,d)!.single.$2;expect(g.grid661![3],5);expect(g.lattice663![8],closeTo(20.6/384,1e-6));expect(g.lattice663![48],closeTo(2*20.6/384,1e-6));
      final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[]}])!;
      expect(ByteData.sublistView(packet.packet(1)).getUint32(0,Endian.little),0x39444d50);
    });
  }
  test('focus centers selected bounds',(){
    final m=NijiViewportControls670.focusMatrix674(const Size(800,600),[-100,-100,100,100],[20,30,40,50])!;
    final z=m.entry(0,0);expect((400+30*2.9)*z+m.entry(0,3),closeTo(400,1e-8));expect((300+40*2.9)*z+m.entry(1,3),closeTo(300,1e-8));
    expect(NijiViewportControls670.focusMatrix674(Size.zero,[0,0,1,1],[0,0,1,1]),isNull);
  });
}
