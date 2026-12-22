import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_path_bake692.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'niji614_test.dart' show fixture;

void main(){
  test('static translation bake merges existing sparse child keys and keeps INP tail',(){
    final a=fixture();
    const mid=PuppetKey609(0,1,0);
    final d=mid.write(mid.write(a,1,[3,4,3,4]),2,List<double>.generate(a.parts[2].vertices.length,(i)=>i.isEven?2.0:-1.0));
    final bytes=d.encode();final (b,error)=PuppetPathBake692.bake(d,1);
    expect(error,lessThan(1e-7));expect(mid.binding(b,1),isNull);expect(mid.binding(b,2),isNotNull);
    for(final x in [0.0,.25,.5,.75,1.0]){
      final old=PuppetPose606.evaluate(d,{0:(x,0.0)}),next=PuppetPose606.evaluate(b,{0:(x,0.0)});
      expect(next.unsupported,0);
      final v=old.document.parts[2].vertices,w=next.document.parts[2].vertices;
      for(var i=0;i<v.length;i++){expect(w[i],closeTo(v[i],1e-7));}
    }
    expect(b.parts[2].vertices,d.parts[2].vertices);expect(b.tail,d.tail);expect(d.encode(),bytes);
    expect(PuppetPathBake692.allowed(b,1),false);
  });
  test('static curved bake preserves exact key poses and reports midpoint error',(){
    final a=fixture().changed(1,(r)=>r['vertices']=[-10.0,0.0,0.0,0.0,10.0,0.0]);
    final d=const PuppetKey609(0,2,0).write(const PuppetKey609(0,0,0).write(a,1,[0,0,0,0,0,0]),1,[0,0,0,14,0,0]);
    final (b,error)=PuppetPathBake692.bake(d,1);
    expect(error.isFinite,true);expect(error,greaterThan(0));
    for(final x in [0.0,.5,1.0]){
      final u=PuppetPose606.evaluate(d,{0:(x,0.0)}).document.parts[2].vertices;
      final v=PuppetPose606.evaluate(b,{0:(x,0.0)}).document.parts[2].vertices;
      for(var i=0;i<u.length;i++){expect(v[i],closeTo(u[i],1e-7));}
    }
    expect(PuppetDocument.parse(b.encode()).tail,d.tail);
  });
  test('reject dynamic paths and multi-parameter coupling without mutation',(){
    final d=const PuppetKey609(0,1,0).write(fixture(),1,[3,4,3,4]);
    expect(PuppetPathBake692.allowed(d.changed(1,(r)=>r['dynamic_deformation']=true),1),false);
    final a=d.addParameter608(xy:false,signed:true);
    final b=const PuppetKey609(1,1,0).write(a,2,List<double>.filled(a.parts[2].vertices.length,1.0));
    final bytes=b.encode();expect(()=>PuppetPathBake692.bake(b,1),throwsFormatException);expect(b.encode(),bytes);
  });
}
