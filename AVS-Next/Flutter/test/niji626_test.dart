import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_bone625.dart';
import 'package:avs_next/puppet_bone626.dart';

void main(){
  test('rest endpoint moves once without changing pose, Z or child',(){
    final a=PuppetBone625.addBone(PuppetBone625.addRoot(PuppetDocument.empty('rig'),0),1),b=PuppetBone625.addBone(a,2);
    final c=PuppetBone626.moveRest(b,2,true,const Offset(20,-15));
    expect(PuppetBone625.tail(c.parts[2]),[20,85,0]);expect(PuppetBone625.head(c.parts[2]),PuppetBone625.head(b.parts[2]));
    expect(c.parts[2].raw['transform'],b.parts[2].raw['transform']);expect(c.parts[3].raw,b.parts[3].raw);expect(c.tail,b.tail);
    expect(PuppetBone625.tail(b.parts[2]),[0,100,0]);expect(identical(PuppetBone626.moveRest(b,2,false,Offset.zero),b),true);
    expect(()=>PuppetBone626.moveRest(b,2,true,const Offset(double.nan,0)),throwsFormatException);
  });
  test('native source settings and rule roundtrip without touching target',(){
    final png=Uint8List.fromList([137,80,78,71,13,10,26,10]);
    final a=PuppetDocument.empty('rig').appendImage(0,'face',png,100,200).wrapGrid613(1,1);
    final b=PuppetBone625.addRoot(a,0),c=PuppetBone625.standard(b,3),bone=PuppetBone625.bones(c,3).first;
    final id=bone.raw['uuid'] as int,d=PuppetBone625.link(c,3,1,bone.index);
    final e=PuppetBone626.editSource(d,3,1,id,'weight',.4),f=PuppetBone626.editSource(e,3,1,id,'depthScale',0),g=PuppetBone626.editRule(f,3,1,'falloff','linear');
    final h=PuppetBone626.editRule(g,3,1,'maxInfluences',2),round=PuppetDocument.parse(h.encode()),link=PuppetBone626.binding(round,3,1);
    expect(PuppetBone626.sourceValue(link,id,'weight'),.4);expect(PuppetBone626.sourceValue(link,id,'depthScale'),.01);expect(PuppetBone626.rule(link)['falloff'],'linear');expect(PuppetBone626.rule(link)['maxInfluences'],2);
    expect(h.parts[1].raw,d.parts[1].raw);expect(h.tail,d.tail);expect(PuppetBone626.sourceValue(PuppetBone626.binding(d,3,1),id,'weight'),1);
    expect(()=>PuppetBone626.editRule(h,3,1,'maxInfluences',1.5),throwsFormatException);expect(()=>PuppetBone626.editSource(h,3,1,id,'invalid',1),throwsFormatException);
  });
  test('source rotation normalized to upstream interval',(){
    expect(PuppetBone626.normalizeRotation(3.141592653589793),closeTo(-3.141592653589793,1e-9));
    expect(PuppetBone626.normalizeRotation(-7),inInclusiveRange(-3.141592653589793,3.141592653589793));
  });
}
