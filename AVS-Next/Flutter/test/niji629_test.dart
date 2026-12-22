import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_ik629.dart';
import 'package:avs_next/puppet_skin628.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'niji627_test.dart' show fixture;

void main(){
  test('two connected bones reach the target, both bend directions, preserve lengths',(){
    final d=fixture(),a=d.parts[4].raw['uuid'] as int,b=d.parts[5].raw['uuid'] as int;
    for(final reverse in [false,true]){
      final poses=PuppetIk629.solve(d,3,b,{},const Offset(100,100),reverse:reverse),rt=PuppetSkin628.runtime(d,3,poses);
      expect((PuppetIk629.tip(rt[b]!)-const Offset(100,100)).distance,lessThan(1e-7));
      expect((PuppetIk629.xy(rt[b]!.posed)-PuppetIk629.xy(rt[a]!.posed)).distance,closeTo(100,1e-7));
      expect((PuppetIk629.tip(rt[b]!)-PuppetIk629.xy(rt[b]!.posed)).distance,closeTo(100,1e-7));
    }
  });
  test('outer unreachable target and folded zero target',(){
    final d=fixture(),b=d.parts[5].raw['uuid'] as int;
    for(final pair in [(const Offset(0,400),const Offset(0,200)),(Offset.zero,Offset.zero)]){
      final p=PuppetIk629.solve(d,3,b,{},pair.$1),rt=PuppetSkin628.runtime(d,3,p);
      expect((PuppetIk629.tip(rt[b]!)-pair.$2).distance,lessThan(1e-7));
    }
  });
  test('reject locked, disconnected, nonplanar chains',(){
    final d=fixture(),b=d.parts[5].raw['uuid'] as int;
    for(final changed in [d.changed(4,(r)=>r['lockRotation']=true),d.changed(5,(r)=>r['lockToRoot']=true),d.changed(5,(r)=>r['restHead']=[1,100,0]),d.changed(5,(r)=>r['restTail']=[0,200,10])]){
      expect(()=>PuppetIk629.solve(changed,3,b,{},const Offset(100,100)),throwsFormatException);
    }
  });
  test('IK pose bakes normal key without mutating the rig',(){
    final d=fixture(),b=d.parts[5].raw['uuid'] as int,key=const PuppetKey609(0,2,0),old=const PuppetKey609(0,0,0);
    final before=old.write(d,1,List<double>.filled(8,1)),p=PuppetIk629.solve(before,3,b,{},const Offset(100,100));
    final after=PuppetSkin628.write(before,key,3,1,p);
    expect(key.offsets(after,1).any((v)=>v.abs()>1),true);expect(old.offsets(after,1),old.offsets(before,1));expect(after.parts[3].raw,before.parts[3].raw);
  });
}
