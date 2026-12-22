import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_skin628.dart';
import 'package:avs_next/puppet_bone626.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_document.dart';
import 'niji627_test.dart' show fixture;

void near(SkinVec628 a,SkinVec628 b)=>expect((a-b).length,lessThan(1e-8));
void main(){
  test('rest alignment including antiparallel and nonplanar bones',(){
    for(final d in [const SkinVec628(0,-1,0),const SkinVec628(1,2,3),const SkinVec628(0,0,1)]){
      final q=SkinQuat628.rest(d,.4);
      near(q.apply(const SkinVec628(0,1,0)),d.unit());
      near(q.inverse.apply(q.apply(d)),d);
    }
  });
  test('rest is identity, depth changes yaw deformation',(){
    final a=fixture(),id=a.parts[4].raw['uuid'] as int;
    final b=a.changed(1,(r)=>r['depths']=[1.0,1.0,1.0,1.0]);
    final rest=PuppetSkin628.offsets(b,3,1,{});
    expect(rest.every((v)=>v.abs()<1e-8),true);
    final moved=PuppetSkin628.offsets(b,3,1,{id:const SkinPose628(rotation:SkinVec628(0,.4,0))});
    expect(moved.any((v)=>v.abs()>1e-3),true);
  });
  test('parent translation propagates and lockTranslation is respected',(){
    final a=fixture(),id=a.parts[4].raw['uuid'] as int,child=a.parts[5].raw['uuid'] as int;
    const move=SkinPose628(translation:SkinVec628(12,3,6));
    final rest=PuppetSkin628.runtime(a,3,{}),posed=PuppetSkin628.runtime(a,3,{id:move});
    near(posed[child]!.posed-rest[child]!.posed,move.translation);
    final b=a.changed(4,(r)=>r['lockTranslation']=true);
    near(PuppetSkin628.runtime(b,3,{id:move})[child]!.posed,rest[child]!.posed);
    final c=a.changed(5,(r)=>r['allowParentToTargets']=false);
    near(PuppetSkin628.runtime(c,3,{id:move})[child]!.posed,rest[child]!.posed);
  });
  test('spatial bake preserves rest and other keys, refuses overwrite and source rotation',(){
    final a=fixture(),id=a.parts[4].raw['uuid'] as int;
    const other=PuppetKey609(0,0,0),key=PuppetKey609(0,2,0);
    final b=other.write(a,1,List<double>.filled(8,1));
    final c=PuppetDocument.parse(PuppetSkin628.write(b,key,3,1,{id:const SkinPose628(translation:SkinVec628(10,0,0))}).encode());
    expect(c.parts[3].raw,b.parts[3].raw);expect(c.tail,b.tail);expect(other.offsets(c,1),other.offsets(b,1));
    expect(key.offsets(c,1).any((v)=>v.abs()>1),true);
    expect(()=>PuppetSkin628.write(c,key,3,1,{}),throwsFormatException);
    final rot=PuppetBone626.editSource(a,3,1,id,'rotation',math.pi/4);
    expect(()=>PuppetSkin628.offsets(rot,3,1,{}),throwsFormatException);
  });
}
