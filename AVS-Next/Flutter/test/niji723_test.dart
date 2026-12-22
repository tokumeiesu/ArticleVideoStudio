import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_path_physics690.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'niji708_test.dart' show mixed708;

void main(){
  const key=PuppetKey609(0,1,0);
  for(final outer in [false,true]){
    test('mixed rigid chain uses original mesh and affine plan, outer=$outer',(){
      final doc=mixed708(outer),saved=doc.encode();
      final pose=PuppetPose606.evaluate(doc,{0:(.5,0.0)});
      expect(pose.unsupported,0);
      expect(pose.pathAffine666.keys,[3]);
      expect(pose.pathSource666!.parts[3].vertices,doc.parts[3].vertices);
      expect(pose.pathCurve668[3],isNotNull);
      final plan=PuppetAffinePlanCache664().resolve(pose,doc)!;
      expect(plan.single.$2.grid661,isNull);
      expect(doc.encode(),saved);
    });
  }
  test('nonrigid stage plus connected rigid residual retains fused and terminal curves',(){
    final doc=key.write(mixed708(false),1,[0,0,5,0]).changed(2,(r)=>r['physics']=PuppetPathPhysics690.defaults('Pendulum'));
    var calls=0;
    final pose=PuppetPose606.evaluate(doc,{0:(.5,0.0)},pathPhysics690:(part,delta){calls++;return [2,3,2,3];});
    expect(calls,1);expect(pose.unsupported,0);expect(pose.pathAffine666,isEmpty);
    final c=pose.pathCurve668[3]!;
    expect(c.fused723,isNotNull);
    expect(c.fused723!.points,hasLength(2));
    final g=PuppetAffinePlanCache664().resolve(pose,doc)!.single.$2;
    expect(g.grid661![3],4);
  });
  test('bad fused candidate falls back to the verified terminal curve',(){
    final m=<double>[1,0,0,1,0,0],uv=<double>[0,0,1,0,0,1],xy=<double>[0,0,1,0,0,1],idx=[0,1,2];
    final frames=<(double,double,double)>[(0,0,0),(1,0,0),(0,0,1)];
    final bad=PuppetCurveTransport668([Offset.zero,const Offset(10,0)],false,m,frames);
    final terminal=PuppetCurveTransport668([Offset.zero,const Offset(1,0)],false,m,frames,fused723:bad);
    expect(PuppetAffineGeometry659.pathCurveChecked668(bad,xy,uv,idx,m,0,0,1,1),isNull);
    final g=PuppetAffineGeometry659.pathCurveChecked668(terminal,xy,uv,idx,m,0,0,1,1);
    expect(g,isNotNull);expect(g!.grid661![3],4);
  });
}
