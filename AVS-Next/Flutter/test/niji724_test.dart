import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'niji708_test.dart' show mixed708;

void main(){
  test('two stretches capture independent second authored correspondence',(){
    const key=PuppetKey609(0,1,0);
    final doc=key.write(key.write(mixed708(false),1,[0,0,4,0]),2,[0,0,0,5]);
    final pose=PuppetPose606.evaluate(doc,{0:(.5,0.0)});
    expect(pose.unsupported,0);
    expect(pose.pathCurve668[3]!.pair724,isNotNull);
  });
  test('two curve transports use PMDD pair, rejected pair retains terminal',(){
    final m=<double>[1,0,0,1,0,0],uv=<double>[0,0,1,0,0,1],idx=[0,1,2];
    final first=PuppetCurveTransport668([Offset.zero,const Offset(2,0)],false,m,[(0,0,0),(1,0,0),(0,0,1)]);
    final terminal=PuppetCurveTransport668([Offset.zero,const Offset(4,0)],false,m,[(0,0,0),(1,1,0),(0,0,1)],pair724:PuppetPathPair724(first,[(0,Offset.zero,const Offset(1,0)),(1,const Offset(1,0),const Offset(1,0)),(0,Offset.zero,const Offset(1,0))]));
    final g=PuppetAffineGeometry659.pathCurveChecked668(terminal,[0,0,5,0,0,1],uv,idx,m,0,0,1,.7);
    expect(g!.grid661![3],11);expect(g.large695!.length,640);
    final bad=PuppetCurveTransport668(terminal.points,false,m,terminal.frames,pair724:PuppetPathPair724(first,[]));
    expect(PuppetAffineGeometry659.pathCurveChecked668(bad,[0,0,5,0,0,1],uv,idx,m,0,0,1,.7)!.grid661![3],4);
  });
}
