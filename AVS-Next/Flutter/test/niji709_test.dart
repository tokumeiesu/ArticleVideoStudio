import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_gpu_memo709.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'niji641_test.dart' as live;
import 'niji673_test.dart' as fixtures;

void main(){
  test('exact key snapshot, null results, signed zero and bounded eviction',(){
    final memo=PuppetGpuMemo709(maxScalars:50,maxEntries:2),values=<double>[1,0];
    var calls=0;
    PuppetAffineGeometry659? build(){calls++;return null;}
    final slot=(1,false,false,'curve');
    memo.resolve(slot,[values],build);memo.resolve(slot,[values],build);
    expect(calls,1);values[0]=2;memo.resolve(slot,[values],build);expect(calls,2);
    values[1]=-0.0;memo.resolve(slot,[values],build);expect(calls,3);
    memo.resolve((2,false,false,'curve'),[[0]],build);memo.resolve((3,false,false,'curve'),[[0]],build);
    expect(memo.entries,2);memo.resolve(slot,[values],build);expect(calls,6);
    memo.resolve(slot,[List.filled(51,0)],build);expect(memo.retainedScalars,lessThanOrEqualTo(50));
    memo.clear();expect(memo.entries,0);expect(memo.hits,0);
  });
  test('unchanged part retains geometry across different pose documents; edited part rebuilds',(){
    final d=live.base641().appendImage(0,'Other',fixtures.png,20,40);
    final cache=PuppetAffinePlanCache664();
    final a=cache.resolve(PuppetPose606(d,0),d)!;
    final p=d.changed(2,(r)=>r['transform']={'trans':[1.0,0.0,0.0]});
    final b=cache.resolve(PuppetPose606(p,0),d)!;
    expect(identical(a.first.$2,b.first.$2),isTrue);
    expect(identical(a.last.$2,b.last.$2),isFalse);
    final uncached=PuppetMeshPlan653.buildAffine659(p,d)!;
    for(var i=0;i<b.length;i++){expect(b[i].$2.vertices,uncached[i].$2.vertices);expect(b[i].$2.rows,uncached[i].$2.rows);expect(b[i].$2.indices,uncached[i].$2.indices);}
    expect(cache.gpuMemo709.hits,1);cache.clear();expect(cache.gpuMemo709.entries,0);
  });
}
