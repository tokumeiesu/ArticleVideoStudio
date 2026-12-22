import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_bone625.dart';

void main(){
  test('standard skeleton matches upstream topology and rest translations',(){
    final a=PuppetBone625.addRoot(PuppetDocument.empty('rig'),0),b=PuppetBone625.standard(a,1),bones=PuppetBone625.bones(b,1);
    expect(bones.length,19);expect(PuppetBone625.unique(b),true);
    final head=bones.firstWhere((p)=>p.name=='Head'),pelvis=bones.firstWhere((p)=>p.name=='Pelvis');
    expect(b.parts[head.parent!].name,'Neck');expect(b.parts[pelvis.parent!].name,'DepthRigRoot');expect(head.raw['allowParentToTargets'],false);
    for(final n in bones){final parent=b.parts[n.parent!],h=PuppetBone625.head(n),ph=parent.raw['type']=='DepthBone'?PuppetBone625.head(parent):[0,0,0];expect(n.raw['transform']['trans'],[for(var i=0;i<3;i++)h[i]-ph[i]]);}
    expect(bones.firstWhere((p)=>p.name=='Foot.L').raw['lockToRoot'],true);expect(PuppetDocument.parse(b.encode()).parts.length,21);expect(b.tail,a.tail);
    expect(()=>PuppetBone625.standard(b,1),throwsFormatException);
  });
  test('source links roundtrip without mutating original or target',(){
    final png=Uint8List.fromList([137,80,78,71,13,10,26,10]);
    final a=PuppetDocument.empty('rig').appendImage(0,'face',png,100,200).wrapGrid613(1,1);
    final b=PuppetBone625.addRoot(a,0),c=PuppetBone625.standard(b,3),bones=PuppetBone625.bones(c,3);
    final n=PuppetBone625.link(c,3,1,bones.first.index),m=PuppetBone625.link(n,3,1,bones.last.index);
    final link=PuppetBone625.bindings(m.parts[3]).single;expect(link['target'],a.parts[1].raw['uuid']);expect(link['targetKind'],'grid');expect(PuppetBone625.sources(link).length,2);expect(PuppetBone625.bindings(c.parts[3]),isEmpty);expect(m.parts[1].raw,a.parts[1].raw);expect(m.tail,a.tail);
    final decoded=PuppetDocument.parse(m.encode());expect(PuppetBone625.bindings(decoded.parts[3]),PuppetBone625.bindings(m.parts[3]));
    expect(identical(PuppetBone625.link(m,3,1,bones.first.index),m),true);
    final removed=PuppetBone625.link(m,3,1,bones.first.index,remove:true);expect(PuppetBone625.sources(PuppetBone625.bindings(removed.parts[3]).single).length,1);
    final empty=PuppetBone625.link(removed,3,1,bones.last.index,remove:true);expect(PuppetBone625.bindings(empty.parts[3]),isEmpty);
    expect(()=>PuppetBone625.link(m,3,2,bones.first.index),throwsFormatException);
  });
  test('rest edit keeps the pose and child references intact',(){final a=PuppetBone625.addBone(PuppetBone625.addRoot(PuppetDocument.empty('rig'),0),1),b=PuppetBone625.addBone(a,2),c=PuppetBone625.rest(b,2,'restHead',0,12);expect(PuppetBone625.head(c.parts[2])[0],12);expect(PuppetBone625.head(b.parts[2])[0],0);expect(c.parts[2].raw['transform'],b.parts[2].raw['transform']);expect(c.parts[3].raw,b.parts[3].raw);expect(c.tail,b.tail);expect(()=>PuppetBone625.rest(c,2,'restHead',0,double.nan),throwsFormatException);});
}
