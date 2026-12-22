import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_anim_tracks644.dart';
import 'package:avs_next/puppet_anim_edit643.dart';
import 'niji642_test.dart' show animated642;
void main(){
 test('frame mapping and hit test',(){for(final length in [1,11,1001]){for(final f in [0,(length-1)~/2,length-1]){final x=PuppetAnimTracks644.xAt(f,800,length);expect(PuppetAnimTracks644.frameAt(x,800,length),f);}}expect(PuppetAnimTracks644.nearest([0,5,10],400,800,11),5);expect(PuppetAnimTracks644.nearest([0,10],400,800,11),isNull);});
 test('copy and paste preserve original and tension',(){final d=animated642().editRoot((r){r['animations']['Move']['lanes'][0]['keyframes'][0]['tension']=.3;}),id=d.parameters.first['uuid'] as int,before=d.encode();final clip=PuppetAnimEdit643.copyFrame644(d,'Move',id,0);final n=PuppetAnimEdit643.pasteFrame644(d,'Move',id,5,clip);final k=PuppetAnimEdit643.keys(n,'Move',id,0)[1];expect(k['frame'],5);expect(k['value'],-1.0);expect(k['tension'],.3);expect(d.encode(),before);});
 test('paste collision is atomic',(){final d=animated642(),id=d.parameters.first['uuid'] as int,before=d.encode();final clip=PuppetAnimEdit643.copyFrame644(d,'Move',id,0);expect(()=>PuppetAnimEdit643.pasteFrame644(d,'Move',id,10,clip),throwsFormatException);expect(d.encode(),before);final n=PuppetAnimEdit643.pasteFrame644(d,'Move',id,10,clip,replace:true);expect(PuppetAnimEdit643.keys(n,'Move',id,0).last['value'],-1.0);});
 test('invalid second axis does not leak first axis paste',(){final d=animated642().editRoot((r){r['param'][0]['is_vec2']=false;}),id=d.parameters.first['uuid'] as int,before=d.encode();final clip=[(axis:0,value:0.0,tension:.5),(axis:1,value:0.0,tension:.5)];expect(()=>PuppetAnimEdit643.pasteFrame644(d,'Move',id,5,clip),throwsFormatException);expect(d.encode(),before);});
}
