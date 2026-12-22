import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_path_bake692.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'niji614_test.dart' show fixture;

void main(){
  const key=PuppetKey609(0,1,0);
  test('three static paths and a branch bake once, retain node IDs and unrelated keys',(){
    var d=fixture().wrapOuterPath671(1).wrapOuterPath671(1);
    final png=Uint8List.fromList([137,80,78,71,13,10,26,10]);
    d=d.appendImage(1,'Branch',png,10,20).appendImage(0,'Other',png,10,20);
    d=key.write(key.write(key.write(d,1,[3,1,3,1]),2,[4,2,4,2]),3,[5,3,5,3]);
    d=key.write(d,4,List<double>.generate(d.parts[4].vertices.length,(i)=>i.isEven?1.0:-1.0));
    d=key.write(d,6,List<double>.filled(d.parts[6].vertices.length,2.0));
    final bytes=d.encode(),other=key.binding(d,6);
    expect(PuppetPathBake692.allowed(d,1),true);
    expect(PuppetPathBake692.allowed(d,2),false);
    final (b,error)=PuppetPathBake692.bake(d,1);
    expect(error,lessThan(1e-7));
    for(final i in [1,2,3]){expect(key.binding(b,i),isNull);expect(b.parts[i].raw['uuid'],d.parts[i].raw['uuid']);}
    for(final i in [4,5]){expect(key.binding(b,i),isNotNull);expect(b.parts[i].vertices,d.parts[i].vertices);}
    for(final x in [0.0,.25,.5,.75,1.0]){
      final a=PuppetPose606.evaluate(d,{0:(x,0.0)}),z=PuppetPose606.evaluate(b,{0:(x,0.0)});
      expect(a.unsupported,0);expect(z.unsupported,0);
      for(final i in [4,5,6]){final u=a.document.parts[i].vertices,v=z.document.parts[i].vertices;for(var j=0;j<u.length;j++){expect(v[j],closeTo(u[j],1e-7));}}
    }
    expect(key.binding(b,6),other);expect(b.tail,d.tail);expect(d.encode(),bytes);
    expect(PuppetPathBake692.allowed(b,1),false);
  });
  test('unkeyed outer path and nonlinear inner path bake exact sampled grid',(){
    var d=fixture().wrapOuterPath671(1).changed(2,(r)=>r['vertices']=[-10.0,0.0,0.0,0.0,10.0,0.0]);
    d=const PuppetKey609(0,0,0).write(d,2,[0,0,0,0,0,0]);
    d=const PuppetKey609(0,2,0).write(d,2,[0,0,0,14,0,0]);
    final (b,error)=PuppetPathBake692.bake(d,1);
    expect(error.isFinite,true);expect(error,greaterThan(0));expect(key.binding(b,2),isNull);
    for(final x in [0.0,.5,1.0]){final u=PuppetPose606.evaluate(d,{0:(x,0.0)}).document.parts[3].vertices,v=PuppetPose606.evaluate(b,{0:(x,0.0)}).document.parts[3].vertices;for(var i=0;i<u.length;i++){expect(v[i],closeTo(u[i],1e-7));}}
  });
  test('reject mixed stage, multiple parameters and opaque source metadata',(){
    final d=key.write(key.write(fixture().wrapOuterPath671(1),1,[1,0,1,0]),2,[2,0,2,0]);
    final invalid=[d.changed(2,(r)=>r['dynamic_deformation']=true),
      const PuppetKey609(1,1,0).write(d.addParameter608(xy:false,signed:true),2,[1,0,1,0]),
      d.editRoot((r){((r['param'] as List)[0]['bindings'] as List).last['extension']='unknown';})];
    for(final a in invalid){final bytes=a.encode();expect(PuppetPathBake692.allowed(a,1),false);expect(()=>PuppetPathBake692.bake(a,1),throwsFormatException);expect(a.encode(),bytes);}
  });
}
