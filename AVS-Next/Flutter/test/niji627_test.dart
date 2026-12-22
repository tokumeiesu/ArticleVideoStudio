import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_bone625.dart';
import 'package:avs_next/puppet_bone626.dart';
import 'package:avs_next/puppet_skin627.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';

PuppetDocument fixture(){
  final a=PuppetDocument.empty('rig').appendImage(0,'face',Uint8List.fromList([137,80,78,71,13,10,26,10]),100,200).wrapGrid613(1,1).addParameter608(xy:false,signed:true);
  final b=PuppetBone625.addBone(PuppetBone625.addRoot(a,0),3);
  final c=PuppetBone625.addBone(b,4);
  return PuppetBone625.link(PuppetBone625.link(c,3,1,4),3,1,5);
}
void main(){
  test('top K, normalized and deterministic, empty influence safe',(){
    final w=PuppetSkin627.weights([(5,2.0),(2,2.0),(1,1.0)],2);
    expect(w,[(2,.5),(5,.5)]);expect(PuppetSkin627.weights([(1,0.0)],2),isEmpty);
    expect(PuppetSkin627.distanceSquared(const Offset(2,3),Offset.zero,const Offset(0,5)),4);
    expect(PuppetSkin627.score(4,2,1,false),closeTo(math.exp(-1),1e-12));
  });
  test('parent roll propagates, disabled inheritance and lock honored',(){
    final a=fixture(),id=a.parts[4].raw['uuid'] as int,child=a.parts[5].raw['uuid'] as int;
    final b=PuppetBone626.editSource(a,3,1,id,'weight',0);
    final rest=PuppetSkin627.offsets(b,3,1,{}),moved=PuppetSkin627.offsets(b,3,1,{id:math.pi/4});
    expect(rest.every((v)=>v.abs()<1e-9),true);expect(moved.any((v)=>v.abs()>1),true);
    final c=b.changed(5,(r)=>r['allowParentToTargets']=false);
    expect(PuppetSkin627.offsets(c,3,1,{id:math.pi/4}).every((v)=>v.abs()<1e-9),true);
    final d=c.changed(5,(r)=>r['lockRotation']=true);
    expect(PuppetSkin627.offsets(d,3,1,{child:math.pi/4}).every((v)=>v.abs()<1e-9),true);
  });
  test('writes standard deform, preserves other keys, renders child deformation',(){
    final a=fixture(),id=a.parts[4].raw['uuid'] as int;const other=PuppetKey609(0,0,0),key=PuppetKey609(0,2,0);
    final b=other.write(a,1,List<double>.filled(8,1));
    final c=PuppetDocument.parse(PuppetSkin627.write(b,key,3,1,{id:.4}).encode());
    expect(c.parts[3].raw,b.parts[3].raw);expect(c.tail,b.tail);expect(other.offsets(c,1),other.offsets(b,1));expect(key.offsets(c,1).any((v)=>v.abs()>1),true);
    final posed=PuppetPose606.evaluate(c,{0:(1.0,0.0)});expect(posed.unsupported,0);expect(posed.document.parts[2].vertices,isNot(c.parts[2].vertices));
    expect(()=>PuppetSkin627.write(c,key,3,1,{}),throwsFormatException);
  });
  test('unsupported source rotation is rejected, not silently ignored',(){
    final a=fixture(),id=a.parts[4].raw['uuid'] as int,b=PuppetBone626.editSource(a,3,1,id,'rotation',.5);
    expect(()=>PuppetSkin627.offsets(b,3,1,{}),throwsFormatException);
  });
}
