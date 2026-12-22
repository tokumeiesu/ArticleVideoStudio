import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_path614.dart';
import 'niji614_test.dart' show fixture;

void main(){
  test('nonrigid Bezier/Spline and stretched line enter curve plan',(){
    const key=PuppetKey609(0,1,0);
    for(final spline in [false,true]){
      final a=fixture().changed(1,(r){r['vertices']=[-10.0,0.0,0.0,5.0,10.0,0.0];r['curve_type']=spline?1:0;});
      final d=key.write(a,1,[0,0,0,1,2,0]);
      final p=PuppetPose606.evaluate(d,{0:(.5,0.0)});
      expect(p.unsupported,0);expect(p.pathAffine666,isEmpty);expect(p.pathCurve668.keys,[2]);
      final g=PuppetAffinePlanCache664().resolve(p,d)!.single.$2;
      expect(g.grid661![3],4);expect(g.grid661![9],spline?1:0);
      final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[{'texture':2,'mode':0,'threshold':.5,'geometry':g}]}])!;
      expect(ByteData.sublistView(packet.packet(3)).getUint32(0,Endian.little),0x38444d50);
      expect(packet.lattices663!.length,1152);
    }
    final d=key.write(fixture(),1,[0,0,5,0]);final p=PuppetPose606.evaluate(d,{0:(.5,0.0)});
    expect(PuppetAffinePlanCache664().resolve(p,d)!.single.$2.grid661![3],4);
  });
  test('degenerate tangent and mismatched CPU result stay fallback',(){
    final m=<double>[1,0,0,1,0,0],uv=<double>[0,0,1,0,0,1],idx=[0,1,2];
    final frames=< (double,double,double)>[(0,0,0),(.5,0,0),(1,0,0)];
    final collapsed=PuppetCurveTransport668([Offset.zero,Offset.zero],false,m,frames);
    expect(PuppetAffineGeometry659.pathCurveChecked668(collapsed,uv,uv,idx,m,0,0,1,1),isNull);
    final line=PuppetCurveTransport668([Offset.zero,const Offset(2,0)],false,m,frames);
    expect(PuppetAffineGeometry659.pathCurveChecked668(line,uv,uv,idx,m,0,0,100,1),isNull);
  });
}
