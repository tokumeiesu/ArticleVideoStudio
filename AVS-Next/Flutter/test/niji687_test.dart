import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_welding673.dart';
import 'package:avs_next/puppet_weld_refine675.dart';
import 'niji641_test.dart' as live;
import 'niji673_test.dart' as fixtures;

void main(){
  test('dense seam scatter-add chooses full side independent of node order',(){
    for(final dense in [1,2]){
      final coarse=3-dense;
      var d=live.base641().appendImage(0,'Other',fixtures.png,20,40);
      d=d.changed(dense,(r)=>(r['mesh'] as Map)['verts']=[0.0,0.0,2.0,0.0,10.0,10.0,10.0,20.0]);
      d=d.changed(coarse,(r)=>(r['mesh'] as Map)['verts']=[1.0,1.0,20.0,0.0,20.0,10.0,20.0,20.0]);
      d=PuppetWelding673.add(d,dense,coarse);
      expect(PuppetWelding673.links(d.parts[dense]).single['indices'],[0,0,-1,-1]);
      expect(PuppetWelding673.links(d.parts[coarse]).single['indices'],[1,-1,-1,-1]);
      d=PuppetWelding673.change(d,dense,weight:.25);
      d=PuppetDocument.parse(d.encode());final before=d.encode();
      final pose=PuppetPose606.evaluate(d,{});expect(pose.unsupported,0);
      expect(pose.document.parts[dense].vertices.take(4),[.75,.75,1.25,.75]);
      expect(pose.document.parts[coarse].vertices.take(2),[1.0,.5]);
      expect(d.encode(),before);
      final bad=d.changed(coarse,(r)=>r['weldedLinks'][0]['indices']=[2,-1,-1,-1]);
      expect(()=>PuppetWelding673.validate(bad),throwsFormatException);
      expect(PuppetWelding673.has(PuppetWelding673.change(d,coarse,remove:true)),false);
    }
  });
  test('rigged boundary split extends authored and unset keys atomically',(){
    var d=live.base641().appendImage(0,'Left',fixtures.png,20,40).changed(2,(r)=>r['transform']['trans']=[-20.0,0.0,0.0]).subdivide(2).addParameter608(xy:false,signed:true);
    const key=PuppetKey609(0,0,0);
    d=key.write(d,1,[0.0,2.0,4.0,6.0,8.0,10.0,12.0,14.0]);
    final before=d.encode();final r=PuppetWeldRefine675.refine(d,2,1);
    expect(r.parts[1].vertices.length,10);expect(r.parts[1].vertices.sublist(8),[-10.0,0.0]);
    expect(key.offsets(r,1),[0.0,2.0,4.0,6.0,8.0,10.0,12.0,14.0,2.0,4.0]);
    expect(r.parameters[0]['bindings'][0]['isSet'],d.parameters[0]['bindings'][0]['isSet']);
    expect(r.parameters[0]['bindings'][0]['values'][1][0].length,5);
    expect(r.tail,d.tail);expect(d.encode(),before);
    final welded=PuppetWelding673.add(d,2,1);expect(PuppetPose606.evaluate(welded,{0:(0.0,0.0)}).unsupported,0);
  });
  test('unknown deformation payload blocks topology mutation',(){
    var d=live.base641().appendImage(0,'Left',fixtures.png,20,40).changed(2,(r)=>r['transform']['trans']=[-20.0,0.0,0.0]).subdivide(2).addParameter608(xy:false,signed:true);
    d=const PuppetKey609(0,0,0).write(d,1,List.filled(8,0.0));
    d=d.editRoot((r)=>r['param'][0]['bindings'][0]['unknownVertexData']=[0]);
    expect(PuppetWeldRefine675.allowed687(d,1),false);
    expect(identical(PuppetWeldRefine675.refine(d,2,1),d),true);
  });
}
