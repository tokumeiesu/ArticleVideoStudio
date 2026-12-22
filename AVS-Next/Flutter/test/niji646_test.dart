import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_anim_batch646.dart';
import 'package:avs_next/puppet_anim_edit643.dart';
import 'package:avs_next/puppet_document.dart';
import 'niji642_test.dart' show animated642;

PuppetDocument fixture(){
  final d=animated642();return d.editRoot((r){
    final p=r['param'][0];p['is_vec2']=true;p['min']=[-1.0,-1.0];p['max']=[1.0,1.0];p['defaults']=[0.0,0.0];p['axis_points']=[[0.0,.5,1.0],[0.0,1.0]];
    final a=r['animations']['Move'];final ls=a['lanes'];
    ls[0]['keyframes']=[{'frame':1,'value':-.5,'tension':.2,'unknown':'keep'},{'frame':3,'value':.1},{'frame':10,'value':1.0}];
    ls.add({'uuid':p['uuid'],'target':1,'merge_mode':'Forced','interpolation':'Linear','unknown_lane':42,'keyframes':[{'frame':1,'value':.5},{'frame':3,'value':.3}]});
  });
}
void main(){
 test('group move across axes permits moving into old selected frames',(){final d=fixture(),id=d.parameters.first['uuid'] as int,before=d.encode();final sel=PuppetAnimBatch646.range(d,'Move',1,3);expect(sel.length,4);final n=PuppetAnimBatch646.move(d,'Move',sel,2);expect(PuppetAnimEdit643.keys(n,'Move',id,0).map((k)=>k['frame']),[3,5,10]);expect(PuppetAnimEdit643.keys(n,'Move',id,1).map((k)=>k['frame']),[3,5]);expect(PuppetAnimEdit643.keys(n,'Move',id,0).first['unknown'],'keep');expect(PuppetAnimEdit643.keys(n,'Move',id,0).first['tension'],.2);expect(d.encode(),before);});
 test('collision and bounds are atomic',(){final d=fixture(),before=d.encode();final sel=PuppetAnimBatch646.range(d,'Move',1,3);expect(()=>PuppetAnimBatch646.move(d,'Move',sel,7),throwsFormatException);expect(()=>PuppetAnimBatch646.move(d,'Move',sel,-2),throwsFormatException);expect(d.encode(),before);});
 test('batch deletion preserves unrelated keys and drops emptied lanes',(){final d=fixture(),id=d.parameters.first['uuid'] as int,before=d.encode();final n=PuppetAnimBatch646.remove(d,'Move',PuppetAnimBatch646.range(d,'Move',1,3));expect(PuppetAnimEdit643.lanes(n,'Move').length,1);expect(PuppetAnimEdit643.keys(n,'Move',id,0).single['frame'],10);expect(d.encode(),before);});
 test('range filter, missing selection, no-op and selected identity',(){final d=fixture(),id=d.parameters.first['uuid'] as int;final sel=PuppetAnimBatch646.range(d,'Move',0,10,uuid:id,axis:1);expect(sel,{(id,1,1),(id,1,3)});expect(PuppetAnimBatch646.shifted(sel,1),{(id,1,2),(id,1,4)});expect(identical(PuppetAnimBatch646.move(d,'Move',sel,0),d),isTrue);expect(()=>PuppetAnimBatch646.remove(d,'Move',{(id,1,9)}),throwsFormatException);});
}
