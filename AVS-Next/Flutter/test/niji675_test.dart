import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_welding673.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_weld_refine675.dart';
import 'niji641_test.dart' as live;
import 'niji673_test.dart' as fixtures;

void main(){
  PuppetDocument model()=>live.base641()
    .appendImage(0,'Left',fixtures.png,20,40).changed(2,(r)=>r['transform']['trans']=[-20.0,0.0,0.0])
    .appendImage(0,'Right',fixtures.png,20,40).changed(3,(r)=>r['transform']['trans']=[20.0,0.0,0.0]);
  test('two independent seams, edit and remove only selected reciprocal link',(){
    final original=model();var d=PuppetWelding673.add(original,1,2);d=PuppetWelding673.add(d,1,3);
    expect(PuppetWelding673.links(d.parts[1]).length,2);
    d=PuppetWelding673.change(d,1,targetIndex:2,weight:.25);
    expect(PuppetWelding673.links(d.parts[2]).single['weight'],.75);
    expect(PuppetWelding673.links(d.parts[3]).single['weight'],.5);
    d=PuppetDocument.parse(d.encode()).changed(2,(r)=>r['transform']['trans']=[-25.0,0.0,0.0]).changed(3,(r)=>r['transform']['trans']=[25.0,0.0,0.0]);
    final pose=PuppetPose606.evaluate(d,{});expect(pose.unsupported,0);
    final center=pose.document.parts[1].worldVertices;
    expect(center[0],closeTo(-13.75,1e-8));expect(center[4],closeTo(12.5,1e-8));
    d=PuppetWelding673.change(d,1,targetIndex:2,remove:true);
    expect(PuppetWelding673.links(d.parts[2]),isEmpty);expect(PuppetWelding673.links(d.parts[1]).single['targetUUID'],d.parts[3].raw['uuid']);
  });
  test('overlap is rejected without modifying previous link',(){
    final d=PuppetWelding673.add(model(),1,2).changed(3,(r)=>r['transform']['trans']=[-20.0,0.0,0.0]);final before=d.encode();
    expect(()=>PuppetWelding673.add(d,1,3),throwsFormatException);expect(d.encode(),before);
  });
  test('straight boundary refinement preserves vertices UV and splits face',(){
    final original=model().subdivide(2);final r=PuppetWeldRefine675.refine(original,2,1);
    expect(r.parts[1].vertices.take(8),original.parts[1].vertices);
    expect(r.parts[1].vertices.sublist(8),[-10.0,0.0]);
    expect(puppetNumbers(r.parts[1].mesh!['uvs']).sublist(8),[0.0,.5]);
    expect(r.parts[1].indices.length,9);
    final d=PuppetWelding673.add(original,2,1);PuppetWelding673.validate(d);
    expect(d.parts[1].vertices.length,10);expect(PuppetWelding673.links(d.parts[1]).single['indices'].where((i)=>(i as int)>=0).length,3);
  });
}
