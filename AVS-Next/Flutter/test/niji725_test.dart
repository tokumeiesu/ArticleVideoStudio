import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'niji708_test.dart' show mixed708;

void main(){
  test('pair preserves independent second input map with rigid output suffix',(){
    final identity=<double>[1,0,0,1,0,0],mid=<double>[1,0,0,1,1,0],out=<double>[1,0,0,1,3,2];
    final frames=<(double,double,double)>[(0,0,0),(1,0,0),(0,0,1)];
    final first=PuppetCurveTransport668([Offset.zero,const Offset(2,0)],false,mid,frames);
    final second=PuppetCurveTransport668([Offset.zero,const Offset(4,0)],false,out,frames,pair724:PuppetPathPair724(first,[(0,Offset.zero,const Offset(1,0)),(1,const Offset(1,0),const Offset(1,0)),(0,Offset.zero,const Offset(1,0))],input725:identity));
    final g=PuppetAffineGeometry659.pathPair724(second,[4,2,9,2,4,3],[0,0,1,0,0,1],[0,1,2],identity,0,0,1,.7);
    expect(g,isNotNull);expect(g!.grid661![3],11);expect(g.grid661![13],0);
  });
  for(final n in [120,121,145,146,153,154]){
    test('compact pair plane capacity $n',(){
      final m=<double>[1,0,0,1,0,0],frames=<(double,double,double)>[for(var i=0;i<n;i++)(.5,0,0)];
      final first=PuppetCurveTransport668([Offset.zero,const Offset(2,0)],false,m,frames);
      final second=PuppetCurveTransport668([Offset.zero,const Offset(4,0)],false,m,frames,pair724:PuppetPathPair724(first,[for(var i=0;i<n;i++)(.5,const Offset(1,0),const Offset(1,0))]));
      final indices=<int>[for(var i=0;i<n;i++)i];while(indices.length%3!=0){indices.add(0);}
      final g=PuppetAffineGeometry659.pathPair724(second,[for(var i=0;i<n;i++)...[2.0,0.0]],List<double>.filled(n*2,0),indices,m,0,0,1,.7);
      if(n>153){expect(g,isNull);return;}
      expect(g,isNotNull);expect(g!.vertices.length,n);expect(g.grid661![13],n>120?1:0);expect(g.lattice662==null,n<=120);
      if(n>120)expect(g.lattice663![19],1);if(n>145)expect(g.lattice662![3],1);
    });
  }
  test('nonlinear filters separated by rigid Path and trailing rigid Path retain pair',(){
    const key=PuppetKey609(0,1,0);
    var doc=mixed708(false).wrapOuterPath671(1).wrapOuterPath671(1);
    // Four Paths: outer two static, original static at 3, original dynamic at 4.
    // Make 1 and 3 nonrigid, 2 and 4 rigid. The physical order is 1,2,3,4.
    for(var i=1;i<=4;i++){
      doc=doc.changed(i,(r){r['vertices']=[-10.0,0.0,10.0,0.0];r['transform']={'trans':[0.0,0.0,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]};});
      doc=key.write(doc,i,i==1||i==3?[0,0,4,0]:[1,2,1,2]);
    }
    final pose=PuppetPose606.evaluate(doc,{0:(.5,0.0)});
    expect(pose.unsupported,0);expect(pose.pathCurve668[5]!.fused723!.pair724,isNotNull);
  });
}
