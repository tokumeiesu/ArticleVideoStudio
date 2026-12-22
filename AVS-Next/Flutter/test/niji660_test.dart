import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'niji631_test.dart' show fixture631,key,shift;

PuppetPart node660(List<double> matrix,{bool dynamicGrid=false})=>PuppetPart(0,null,0,{'type':'GridDeformer','dynamic':dynamicGrid},matrix,1,0);
List<double> reference660(PuppetGridDeformer612 spec,PuppetPart grid,PuppetPart child,List<double> xy,List<double> current,List<double> offsets){
  final out=List<double>.of(current),m=child.matrix,g=grid.matrix;
  for(var i=0;i<xy.length;i+=2){
    final a=xy[i],b=xy[i+1];
    final (gx,gy)=PuppetGridDeformer612.inverse(g,m[0]*a+m[2]*b+m[4],m[1]*a+m[3]*b+m[5]);
    final (dx,dy)=spec.sample(offsets,gx,gy);
    final (lx,ly)=PuppetGridDeformer612.inverse(m,g[0]*dx+g[2]*dy,g[1]*dx+g[3]*dy,vector:true);
    out[i]+=lx;out[i+1]+=ly;
  }
  return out;
}
void main(){
  setUp(PuppetGridDeformer612.clearCache660);
  test('static samples reused for changing cage offsets, exact original arithmetic',(){
    final spec=PuppetGridDeformer612([-5,0,10],[-10,20]);
    final g=node660([1.5,.3,-.2,1.1,4,-6]),m=node660([.7,.2,-.4,2,-5,9]);
    final xy=<double>[-20,-10,-5,0,0,0,3,2,20,20];
    final random=math.Random(660);
    for(var frame=0;frame<100;frame++){
      final offsets=List<double>.generate(spec.coordinateCount,(_)=>random.nextDouble()*8-4);
      final current=xy.map((v)=>v+frame*.01).toList();
      expect(spec.warp631(g,m,xy,current,offsets),reference660(spec,g,m,xy,current,offsets));
    }
    expect(PuppetGridDeformer612.cacheHits660,99);expect(PuppetGridDeformer612.cacheMisses660,1);
  });
  test('matrix, lattice and point edits invalidate static plan; dynamic bypasses',(){
    final spec=PuppetGridDeformer612([0,1],[0,1]),g=node660([1,0,0,1,0,0]),m=node660([1,0,0,1,0,0]);
    final points=<double>[.1,.2,.4,.5],offsets=<double>[0,0,1,0,0,0,1,0];
    void run(PuppetGridDeformer612 s,PuppetPart a,PuppetPart b,List<double> p){expect(s.warp631(a,b,p,p,offsets),reference660(s,a,b,p,p,offsets));}
    run(spec,g,m,points);run(spec,g,m,points);expect(PuppetGridDeformer612.cacheHits660,1);
    run(spec,g,node660([1,0,0,1,.2,0]),points);
    run(PuppetGridDeformer612([0,2],[0,1]),g,m,points);
    points[0]=.3;run(spec,g,m,points);
    expect(PuppetGridDeformer612.cacheMisses660,4);
    for(var i=0;i<20;i++){points[0]=i*.05;run(spec,node660([1,0,0,1,0,0],dynamicGrid:true),m,points);}
    expect(PuppetGridDeformer612.cacheHits660,1);expect(PuppetGridDeformer612.cacheMisses660,4);
  });
  test('cache LRU bounded, invalid transforms/offsets rejected',(){
    final spec=PuppetGridDeformer612([0,1],[0,1]),g=node660([1,0,0,1,0,0]);
    final xy=List<double>.filled(20000,.5),offsets=List<double>.filled(8,1);
    for(var i=0;i<20;i++){spec.warp631(g,node660([1,0,0,1,i.toDouble(),0]),xy,xy,offsets);}
    expect(PuppetGridDeformer612.cachedPoints660,lessThanOrEqualTo(120000));
    expect(PuppetGridDeformer612.cacheMisses660,20);
    spec.warp631(g,node660([1,0,0,1,0,0]),xy,xy,offsets);expect(PuppetGridDeformer612.cacheMisses660,21);
    expect(()=>spec.warp631(g,node660([0,0,0,1,0,0]),xy,xy,offsets),throwsFormatException);
    expect(()=>spec.warp631(g,g,xy,xy,[double.nan,...offsets.skip(1)]),throwsFormatException);
  });
  test('nested pose uses static plans without modifying authored document',(){
    final a=PuppetGridDeformer612.wrapOuter631(fixture631(),1,1);
    final doc=key.write(key.write(a,1,[0,0,10,0,0,0,10,0]),2,shift(2));
    final first=PuppetPose606.evaluate(doc,{0:(.5,0.0)});
    final again=PuppetPose606.evaluate(doc,{0:(.5,0.0)});
    expect(first.unsupported,0);expect(again.unsupported,0);
    expect(first.document.parts[3].vertices,again.document.parts[3].vertices);
    expect(PuppetGridDeformer612.cacheHits660,greaterThanOrEqualTo(2));
    expect(doc.parts[3].vertices,a.parts[3].vertices);
  });
}
