import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_node_selection732.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'niji731_test.dart' as tree;
import 'niji641_test.dart' as live;
import 'niji673_test.dart' as fixtures;

void main() {
  test('toggle, reverse-order range, repeated shift, hidden anchor and document reset', () {
    final d=tree.fixture(), sel=PuppetNodeSelection732();
    sel.sync(d,1);
    expect(sel.pick([0,4,5,1,3,2],4,toggle:true),4);
    expect(sel.selected,{1,4});
    expect(sel.pick([0,4,5,1,3,2],2,range:true),2);
    expect(sel.selected,{4,5,1,3,2});
    sel.pick([0,4,5,1,3,2],5,range:true);
    expect(sel.selected,{1,4,5});
    sel.pick([0,4,5,1,3,2],5,toggle:true);
    expect(sel.selected,{1,4});
    sel.pick([0,2],2,range:true);
    expect(sel.selected,{2});
    sel.sync(d,0);expect(sel.selected,{0});
    sel.pick([0,1],1,toggle:true);sel.sync(PuppetDocument.parse(d.encode()),1);
    expect(sel.selected,{1});
  });
  test('batch selection survives same-model property saves by stable UUID and resets on model switch', () {
    final d=tree.fixture(),sel=PuppetNodeSelection732();
    sel.sync(d,1,identity:'model-a');
    sel.pick([0,1,2,3,4,5],3,toggle:true);
    expect(sel.selected,{1,3});
    final edited=d.changed(2,(r)=>r['opacity']=0.25);
    sel.sync(edited,3,identity:'model-a');
    expect(sel.selected,{1,3});
    sel.sync(edited,3,identity:'model-b');
    expect(sel.selected,{3});
  });
  test('batch changes selected raw attributes only; source and texture tail remain intact', () {
    final d=tree.fixture(),before=d.encode();
    final out=PuppetNodeBatch732.apply(d,{1,3},visible:false,opacity:.4,zsort:7);
    expect(out.parts[1].visible,false);expect(out.parts[3].visible,false);
    for(final i in [1,3]){expect(out.parts[i].raw['opacity'],.4);expect(out.parts[i].raw['zsort'],7);}
    for(final i in [0,2,4,5]){expect(out.parts[i].raw['uuid'],d.parts[i].raw['uuid']);expect(out.parts[i].raw['enabled'],d.parts[i].raw['enabled']);expect(out.parts[i].raw['opacity'],d.parts[i].raw['opacity']);}
    expect(out.tail,d.tail);expect(d.encode(),before);
    expect(()=>PuppetNodeBatch732.apply(d,{1,900},visible:false),throwsFormatException);
    expect(()=>PuppetNodeBatch732.apply(d,{1},opacity:double.nan),throwsFormatException);
  });
  test('batch transforms preserve Z, vendor transform fields and apply atomically', () {
    var d=tree.fixture();
    d=d.changed(1,(r)=>r['transform']={'trans':[1.0,2.0,9.0],'rot':[0.1,0.2,0.3],'scale':[2.0,3.0],'vendorPivot':[4.0,5.0]});
    d=d.changed(3,(r)=>r['transform']={'trans':[-1.0,-2.0,7.0],'rot':[0.4,0.5,0.6],'scale':[4.0,5.0],'vendorPivot':[6.0,7.0]});
    final before=d.encode();
    final out=PuppetNodeBatch732.apply(d,{1,3},translationX:8.0,translationY:-4.0,rotationZ:1.25,scaleX:0.5,scaleY:2.0);
    for(final i in [1,3]){
      final tr=out.parts[i].raw['transform'] as Map;
      expect(tr['trans'],[8.0,-4.0,i==1?9.0:7.0]);
      expect(tr['rot'],[i == 1 ? 0.1 : 0.4, i == 1 ? 0.2 : 0.5, 1.25]);
      expect(tr['scale'],[0.5,2.0]);
      expect(tr['vendorPivot'],i==1?[4.0,5.0]:[6.0,7.0]);
    }
    expect(d.encode(),before);
    final onlyX=PuppetNodeBatch732.apply(d,{1,3},translationX:12.0,scaleX:1.5);
    expect((onlyX.parts[1].raw['transform'] as Map)['trans'],[12.0,2.0,9.0]);
    expect((onlyX.parts[3].raw['transform'] as Map)['trans'],[12.0,-2.0,7.0]);
    expect((onlyX.parts[1].raw['transform'] as Map)['scale'],[1.5,3.0]);
    expect((onlyX.parts[3].raw['transform'] as Map)['scale'],[1.5,5.0]);
    expect(()=>PuppetNodeBatch732.apply(d,{1},scaleX:0.0),throwsFormatException);
    expect(()=>PuppetNodeBatch732.apply(d,{1},translationX:double.nan),throwsFormatException);
    final reset=PuppetNodeBatch732.apply(d,{1,3},resetTransform:true);
    for(final i in [1,3]){final tr=reset.parts[i].raw['transform'] as Map;expect(tr['trans'],[0.0,0.0,0.0]);expect(tr['rot'],[0.0,0.0,0.0]);expect(tr['scale'],[1.0,1.0]);}
  });
  test('orphan seam vertices do not exhaust GPU budget; CPU still welds them', () {
    var d=live.base641().appendImage(0,'Other',fixtures.png,20,40);
    // 164 vertices, but only 3 referenced by the sole triangle. Identical
    // pre-weld topology; the second Part is shifted only after link creation.
    for(final i in [1,2]){
      d=d.changed(i,(r){final m=r['mesh'] as Map;m['verts']=[for(var j=0;j<164;j++)...[j*5.0,(j%2)*5.0]];m['uvs']=[for(var j=0;j<164;j++)...[0.0,0.0]];m['indices']=[0,1,2];});
    }
    // Explicit reciprocal identity map avoids automatic seam refinement.
    final u1=d.parts[1].raw['uuid'],u2=d.parts[2].raw['uuid'];
    d=d.changed(1,(r)=>r['weldedLinks']=[{'targetUUID':u2,'indices':List.generate(164,(i)=>i),'weight':.5}]);
    d=d.changed(2,(r){r['weldedLinks']=[{'targetUUID':u1,'indices':List.generate(164,(i)=>i),'weight':.5}];r['transform']['trans']=[2.0,0.0,0.0];});
    final pose=PuppetPose606.evaluate(d,{});
    expect(pose.unsupported,0);
    expect(pose.weldTerms694[1]!.map((t)=>t.$1),[0,1,2]);
    expect(pose.weldTerms694[2]!.map((t)=>t.$1),[0,1,2]);
    expect(pose.document.parts[1].worldVertices[326],closeTo(d.parts[1].worldVertices[326]+1,1e-8));
    expect(pose.document.parts[2].worldVertices[326],closeTo(d.parts[2].worldVertices[326]-1,1e-8));
  });
}
