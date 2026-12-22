import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_path614.dart';
void main(){
  for(final n in [1,64,65,72,73,76,77]){
    test('triple compact capacity $n and fallback',(){
      final m=<double>[1,0,0,1,0,0],frames=<(double,double,double)>[for(var i=0;i<n;i++)(.5,0,0)];
      final points=[Offset.zero,const Offset(2,0)],rest=[for(var i=0;i<n;i++)(.5,const Offset(1,0),const Offset(1,0))];
      final first=PuppetCurveTransport668(points,false,m,frames),second=PuppetCurveTransport668(points,false,m,frames);
      final third=PuppetCurveTransport668(points,false,m,frames,pair724:PuppetPathPair724(second,rest,prefix726:first,middleRest726:rest,middleInput726:m));
      final indices=<int>[for(var i=0;i<n;i++)i];while(indices.length%3!=0){indices.add(0);}
      final g=PuppetAffineGeometry659.pathCurveChecked668(third,[for(var i=0;i<n;i++)...[1.0,0.0]],List<double>.filled(n*2,0),indices,m,0,0,1,.7);
      expect(g,isNotNull);expect(g!.grid661![3],n>76?11:12);
      if(n<=76){expect(g.vertices.length,n);expect(g.lattice662!.length,40);expect(g.lattice663!.length,144);expect(g.large695!.length,640);}
    });
  }
}
