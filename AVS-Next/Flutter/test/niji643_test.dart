import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_anim_edit643.dart';
import 'package:avs_next/puppet_timeline642.dart';
import 'package:avs_next/niji_session607.dart';
import 'niji642_test.dart' show animated642;
void main(){
 test('new animation and axis key round trip preserve source',(){final d=animated642(),before=d.encode(),id=d.parameters.first['uuid'] as int;var n=PuppetAnimEdit643.create(d,'New',60,120);n=PuppetAnimEdit643.setKey(n,'New',id,0,0,-1);n=PuppetAnimEdit643.setKey(n,'New',id,0,60,1);n=PuppetDocument.parse(n.encode());expect(PuppetAnimation642.read(n,'New').sample(NijiSession607(n).defaults(),.5)[0]!.$1,closeTo(.5,1e-8));expect(n.root['animations']['Move'],d.root['animations']['Move']);expect(n.tail,d.tail);expect(d.encode(),before);});
 test('collision and metadata preservation',(){final d=animated642().editRoot((r){r['animations']['Move']['lanes'][0]['keyframes'][0]['unknown']='keep';}),id=d.parameters.first['uuid'] as int;expect(()=>PuppetAnimEdit643.move(d,'Move',id,0,0,10),throwsFormatException);expect(()=>PuppetAnimEdit643.setKey(d,'Move',id,0,0,0),throwsFormatException);final n=PuppetAnimEdit643.move(d,'Move',id,0,0,2);expect(PuppetAnimEdit643.keys(n,'Move',id,0).first['unknown'],'keep');expect(PuppetAnimEdit643.keys(n,'Move',id,0).first['frame'],2);});
 test('replace and remove last key removes lane',(){final d=animated642(),id=d.parameters.first['uuid'] as int;var n=PuppetAnimEdit643.setKey(d,'Move',id,0,0,0,replace:true);n=PuppetAnimEdit643.interpolation(n,'Move',id,0,'Bezier');expect(PuppetAnimEdit643.lanes(n,'Move').first['interpolation'],'Bezier');n=PuppetAnimEdit643.remove(n,'Move',id,0,0);n=PuppetAnimEdit643.remove(n,'Move',id,0,10);expect(PuppetAnimEdit643.lanes(n,'Move'),isEmpty);});
 test('unsupported animation cannot be edited',(){final d=animated642().editRoot((r){r['animations']['Move']['additive']=true;});expect(()=>PuppetAnimEdit643.remove(d,'Move',d.parameters.first['uuid'] as int,0,0),throwsFormatException);expect(()=>PuppetAnimEdit643.create(d,'Move',60,10),throwsFormatException);});
}
