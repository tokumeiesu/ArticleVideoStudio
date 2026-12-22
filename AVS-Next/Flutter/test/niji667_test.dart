import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'niji614_test.dart' show fixture;

void main(){
  test('reusable curve workspace matches original interleaved calls',(){
    final rng=math.Random(667);
    for(var n=2;n<=8;n++){
      for(final spline in [false,true]){
        final points=List.generate(n,(_)=>Offset(rng.nextDouble()*20,rng.nextDouble()*20));
        final e=PuppetPathEvaluator667(points,spline:spline);
        for(final t in [0.0,1.0,.23,.91,.5,0.0,1.0]){
          expect(e.position(t),PuppetPath614.evaluate(points,t,spline:spline));
          expect(e.direction(t,const Offset(1,0)),PuppetPath614.tangent(points,t,const Offset(1,0),spline:spline));
          expect(e.position(t),PuppetPath614.evaluate(points,t,spline:spline));
        }
      }
    }
  });
  test('degenerate tangent uses caller fallback',(){
    for(final spline in [false,true]){
      final e=PuppetPathEvaluator667(List.filled(4,const Offset(3,4)),spline:spline);
      expect(e.direction(.5,const Offset(0,1)),const Offset(0,1));
    }
  });
  test('rotated curved Path enters checked affine plan; bend does not',(){
    const key=PuppetKey609(0,1,0);
    for(final spline in [false,true]){
      final a=fixture().changed(1,(r){r['vertices']=[-10.0,0.0,0.0,5.0,10.0,0.0];r['curve_type']=spline?1:0;});
      final b=key.write(a,1,[10,-10,-5,-5,-10,10]);
      final p=PuppetPose606.evaluate(b,{0:(.5,0.0)});
      expect(p.unsupported,0);expect(p.pathAffine666.keys,[2]);
      final g=PuppetAffinePlanCache664().resolve(p,b)!.single.$2;
      expect(g.rows[0].abs(),lessThan(1e-8));expect(g.rows[1].abs(),greaterThan(0));
      final bend=key.write(a,1,[0,0,0,1,0,0]);
      final q=PuppetPose606.evaluate(bend,{0:(.5,0.0)});
      expect(q.unsupported,0);expect(q.pathAffine666,isEmpty);
    }
  });
}
