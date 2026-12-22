import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_anim_curve645.dart';
import 'package:avs_next/puppet_anim_edit643.dart';
import 'package:avs_next/puppet_timeline642.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/niji_session607.dart';
import 'niji642_test.dart' show animated642;
void main(){
 test('curve parameter coordinate round trip and clamp',(){final r=PuppetAxis606(-2,3,0,[0,1]);for(final v in [-2.0,-1.0,0.0,1.0,3.0]){expect(PuppetAnimCurve645.valueAt(PuppetAnimCurve645.yAt(v,170,r),170,r),closeTo(v,1e-9));}expect(PuppetAnimCurve645.valueAt(-100,170,r),3);expect(PuppetAnimCurve645.valueAt(200,170,r),-2);});
 test('clock wraps or clamps using elapsed time',(){expect(PuppetAnimClock645.frameAt(3,2,.125,11,loop:true),8);expect(PuppetAnimClock645.frameAt(3,2,.125,11,loop:false),10);expect(PuppetAnimClock645.frameAt(0,50,.125,1,loop:true),0);});
 test('curve uses exactly same runtime sampling for all five modes',(){final d=animated642(),id=d.parameters.first['uuid'] as int;for(final mode in PuppetAnimEdit643.modes){final n=PuppetAnimEdit643.interpolation(d,'Move',id,0,mode),a=PuppetAnimation642.read(n,'Move'),range=PuppetAxis606.read(n.parameters.first,0);for(var i=0;i<=100;i++){final f=i/10;expect(range.normalized(a.laneValue645(0,0,(f*a.timestep)/a.timestep)),closeTo(a.sample(NijiSession607(n).defaults(),f*a.timestep)[0]!.$1,1e-7));}}});
 test('vertical key edit retains time tension and unknown attributes',(){final d=animated642().editRoot((r){final k=r['animations']['Move']['lanes'][0]['keyframes'][0];k['tension']=.3;k['unknown']=true;}),id=d.parameters.first['uuid'] as int,before=d.encode();final n=PuppetAnimEdit643.setKey(d,'Move',id,0,0,.25,replace:true),k=PuppetAnimEdit643.keys(n,'Move',id,0).first;expect(k['frame'],0);expect(k['value'],.25);expect(k['tension'],.3);expect(k['unknown'],true);expect(d.encode(),before);});
}
