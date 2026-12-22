import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_contour634.dart';
import 'package:avs_next/puppet_optimum635.dart';
void main(){
  double area(ContourGeometry634 g){final (uv,idx,_)=g;var sum=0.0;for(var i=0;i<idx.length;i+=3){final a=idx[i]*2,b=idx[i+1]*2,c=idx[i+2]*2;final cross=(uv[b]-uv[a])*(uv[c+1]-uv[a+1])-(uv[b+1]-uv[a+1])*(uv[c]-uv[a]);expect(cross,lessThan(0));sum-=cross/2;}return sum;}
  test('Refine rectangle adds internal deformation points',(){final g=PuppetOptimum635.refine(PuppetContour634.geometry(16,List.filled(256,true)),256,256,12);expect(g.$2.length,greaterThan(6));expect(area(g),closeTo(1,1e-9));expect([for(var i=0;i<g.$1.length;i+=2)g.$1[i]>0&&g.$1[i]<1&&g.$1[i+1]>0&&g.$1[i+1]<1],contains(true));});
  test('Hole coverage is preserved',(){final b=PuppetContour634.geometry(8,[for(var y=0;y<8;y++)for(var x=0;x<8;x++)!(x>=2&&x<6&&y>=2&&y<6)]);final g=PuppetOptimum635.refine(b,512,128,12);expect(g.$3,true);expect(area(g),closeTo(.75,1e-9));});
  test('Budget stops before partial shared-edge split',(){final b=PuppetContour634.geometry(8,List.filled(64,true));final g=PuppetOptimum635.refine(b,512,512,24,budget:3);expect(g.$2,b.$2);expect(g.$1,b.$1);expect(()=>PuppetOptimum635.refine(b,512,512,24,budget:1),throwsFormatException);});
}
