import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_gpu_memo709.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'niji614_test.dart' show fixture;

void main(){
  const n=2000;
  final m=<double>[1,0,0,1,0,0],points=[Offset.zero,const Offset(2,0)];
  final frames=<(double,double,double)>[for(var i=0;i<n;i++)(i/(n-1),0.0,0.0)];
  final rest=[for(var i=0;i<n;i++)(i/(n-1),Offset(2*i/(n-1),0),const Offset(1,0))];
  final xy=[for(var i=0;i<n;i++)...[2*i/(n-1),0.0]],uv=List<double>.filled(n*2,0),idx=[for(var i=1;i<n-1;i++)...[0,i,i+1]];
  final first=PuppetCurveTransport668(points,false,m,frames),second=PuppetCurveTransport668(points,false,m,frames);
  final triple=PuppetCurveTransport668(points,false,m,frames,pair724:PuppetPathPair724(second,rest,prefix726:first,middleRest726:rest,middleInput726:m));
  final pair=PuppetCurveTransport668(points,false,m,frames,pair724:PuppetPathPair724(first,rest));
  test('fan preserves all original triangle order with 76-vertex cap',(){
    final chunks=PuppetAffineGeometry659.splitTriangles727(idx,76,32)!;
    expect(chunks.length,27);expect(chunks.expand((c)=>c),idx);
    expect(chunks.every((c)=>c.toSet().length<=76),true);
    expect(PuppetAffineGeometry659.splitTriangles727(idx,76,26),isNull);
  });
  for(final (curve,mode,cap) in [(triple,12,76),(pair,11,153)]){
    test('2000 vertex path batches mode $mode, PMDD encode',(){
      final out=PuppetAffineGeometry659.pathBatches727(curve,xy,uv,idx,m,0,0,1,.8,maxDraws:32)!;
      final groups=PuppetAffineGeometry659.splitTriangles727(idx,cap,32)!;
      expect(out.length,groups.length);expect(out.every((g)=>g.grid661![3]==mode),true);
      expect(out.fold<int>(0,(s,g)=>s+g.indices.length),idx.length);
      final seen=<int,List<double>>{};
      for(var i=0;i<out.length;i++){
        final g=out[i],ids=groups[i].toSet().toList();
        expect(g.indices.map((j)=>ids[j]),groups[i]);expect(g.rows,out.first.rows);
        for(var j=0;j<ids.length;j++){
          final source=ids[j];if(seen.containsKey(source))expect(g.vertices[j],seen[source]);seen[source]=g.vertices[j];
        }
      }
      final packet=PuppetAffinePacket659.encode(768,432,[for(final g in out){'texture':1,'geometry':g,'masks':<Map<String,dynamic>>[],'blend':0}]);
      expect(packet,isNotNull);expect(seen.length,n);
      expect(PuppetAffineGeometry659.pathBatches727(curve,xy,uv,idx,m,0,0,1,.8,maxDraws:1),isNull);
    });
  }
  test('batch cache exact match, immutable output and shared eviction budget',(){
    final cache=PuppetGpuMemo709(maxScalars:100000,maxEntries:1),slot=(1,false,false,'batch');var calls=0;
    List<PuppetAffineGeometry659>? build(){calls++;return PuppetAffineGeometry659.pathBatches727(triple,xy,uv,idx,m,0,0,1,.8,maxDraws:32);}
    final a=cache.resolveBatch727(slot,[[1]],build),b=cache.resolveBatch727(slot,[[1]],build);
    expect(a,isNotNull);expect(identical(a,b),true);expect(calls,1);expect(()=>a!.clear(),throwsUnsupportedError);
    cache.resolve((2,false,false,'other'),[[1]],()=>null);expect(cache.entries,1);cache.resolveBatch727(slot,[[1]],build);expect(calls,2);
  });
  test('renderer only splits normal unmasked Part',(){
    final doc=fixture().changed(2,(r){r['transform']={'trans':[0.0,0.0,0.0],'rot':[0.0,0.0,0.0],'scale':[1.0,1.0]};r['mesh']={'verts':xy,'uvs':uv,'indices':idx};});
    final plain=PuppetMeshPlan653.buildAffine659(doc,doc,pathCurve668:{2:triple})!;
    expect(plain.length,greaterThan(1));expect(plain.every((p)=>p.$2.grid661![3]==12),true);
    final special=doc.changed(2,(r)=>r['blend_mode']=1);
    expect(PuppetMeshPlan653.buildAffine659(special,doc,pathCurve668:{2:triple})!.length,1);
  });
}
