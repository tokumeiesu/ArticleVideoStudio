import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_welding673.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji641_test.dart' as live;

final png=base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAYAAACp8Z5+AAAAEklEQVR4nGO4YKDwHxkzkC4AAH54IfF7HdrcAAAAAElFTkSuQmCC');
void main(){
  test('native link schema, reciprocal weight, static pose, save and delete',(){
    final a=live.base641().appendImage(0,'Other',png,20,40);
    final original=a.encode();var d=PuppetWelding673.add(a,1,2);
    expect(PuppetWelding673.links(d.parts[1]).single['indices'],[0,1,2,3]);
    expect(a.encode(),original);d=PuppetWelding673.change(d,1,weight:.25);
    expect(PuppetWelding673.links(d.parts[2]).single['weight'],.75);
    d=PuppetDocument.parse(d.encode()).changed(2,(r)=>r['transform']['trans']=[10.0,0.0,0.0]);
    final pose=PuppetPose606.evaluate(d,{});expect(pose.unsupported,0);
    final av=pose.document.parts[1].worldVertices,bv=pose.document.parts[2].worldVertices;
    for(var i=0;i<av.length;i++){expect(av[i],closeTo(bv[i],1e-8));expect(av[i],closeTo(d.parts[1].worldVertices[i]+(i.isEven?7.5:0),1e-8));}
    expect(d.parts[1].vertices,a.parts[1].vertices);expect(d.canSubdivide(1),false);
    expect(NijiLiveRig641.validate(d).paths,0);final removed=PuppetWelding673.change(d,2,remove:true);expect(PuppetWelding673.has(removed),false);
  });
  test('nested path pose welded after deformation; stale GPU candidates disabled',(){
    final a=live.path641(false).wrapOuterPath671(1).appendImage(0,'Other',png,20,40);
    final d=PuppetWelding673.add(a,3,4);
    expect(NijiLiveRig641.validate(d).paths,2);
    final p=PuppetPose606.evaluate(d,{0:(1.0,0.0)});
    expect(p.unsupported,0);expect(p.pathCurve668,isEmpty);expect(p.pathOffsets671.keys,[1,2]);
    final av=p.document.parts[3].worldVertices,bv=p.document.parts[4].worldVertices;
    for(var i=0;i<av.length;i++){expect(av[i],closeTo(bv[i],1e-8));expect(av[i],closeTo(d.parts[3].worldVertices[i]+(i.isEven?2:0),1e-8));}
  });
  test('dense matching is admitted; malformed reciprocity does not alter pose',(){
    expect(PuppetWelding673.match([0.0,0.0,.1,0.0],[0.0,0.0]),[0,0]);
    expect(()=>PuppetWelding673.match([0.0,0.0],[4.0,0.0]),throwsFormatException);
    final a=live.base641().appendImage(0,'Other',png,20,40),d=PuppetWelding673.add(a,1,2).changed(2,(r)=>r.remove('weldedLinks'));
    final p=PuppetPose606.evaluate(d,{});expect(p.unsupported,1);expect(p.document.encode(),d.encode());
  });
}
