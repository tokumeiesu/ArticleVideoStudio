import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_animation_choice648.dart';
import 'package:avs_next/gpu_frame.dart';
import 'niji642_test.dart' show animated642;
void main(){
 test('auto, rest, names and missing names remain distinct',(){
  expect(PuppetAnimationChoice648.resolve(['A'],null),'A');
  expect(PuppetAnimationChoice648.resolve(['A','B'],null),isNull);
  expect(()=>PuppetAnimationChoice648.resolve(['A'],' '),throwsFormatException);
 });
 test('same source different choices select distinct animation and rest',(){
  final d=animated642().editRoot((r){r['animations']['Other']=r['animations']['Move'];});
  expect(PuppetAnimationChoice648.animation(d,null),isNull);
  expect(PuppetAnimationChoice648.animation(d,''),isNull);
  expect(PuppetAnimationChoice648.animation(d,'Move')!.name,'Move');
  expect(PuppetAnimationChoice648.animation(d,'Other')!.name,'Other');
  expect(()=>PuppetAnimationChoice648.animation(d,'Missing'),throwsFormatException);
 });
 test('request and identity distinguish selection, including explicit rest',(){
  final v=<String,dynamic>{'id':'p','kind':'puppet','path':'model.inx','transform':{'x':0,'y':0,'scale':1,'rotation':0,'opacity':1},'source_size':[768,432],'puppet_time647':[25,1000]};
  GpuFrameSpec spec(String? a)=>GpuFrameSpec.from([{...v,if(a!=null)'puppet_animation648':a}],const ui.Size(768,432))!;
  final auto=spec(null),rest=spec(''),name=spec('Move');
  expect((jsonDecode(auto.request)['layers'] as List).single.containsKey('puppet_animation648'),isFalse);
  expect((jsonDecode(rest.request)['layers'] as List).single['puppet_animation648'],'');
  expect((jsonDecode(name.request)['layers'] as List).single['puppet_animation648'],'Move');
  expect({auto.scene,rest.scene,name.scene}.length,3);expect({auto.content,rest.content,name.content}.length,3);
 });
 test('placement metadata distinguishes empty and absent',(){
  expect(PuppetAnimationChoice648.choice({'legacy':null}),isNull);
  expect(PuppetAnimationChoice648.choice({'legacy':{'puppet_animation648':''}}),'');
  expect(PuppetAnimationChoice648.choice({'legacy':{'puppet_animation648':'Move'}}),'Move');
 });
}
