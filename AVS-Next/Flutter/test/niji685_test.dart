import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_key_sample685.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_key_tools611.dart';
import 'package:avs_next/niji_live_rig641.dart';
import 'niji611_test.dart' show fixture;
import 'niji641_test.dart' show grid641,path641;

void main(){
  test('sparse vector sampling matches upstream scalar oracle in both channels',(){
    final cases=jsonDecode(File('test/niji684_oracle.json').readAsStringSync()) as List;
    for(final c in cases){
      List<double> axis(dynamic raw)=>(raw as List).map((v)=>(v as num).toDouble()).toList();
      final xs=axis(c['x']),ys=axis(c['y']),a=c['authored'] as List;
      final b={'values':[for(final row in a)[for(final v in row as List)v==null?null:[(v as num).toDouble(),-2.0*v.toDouble()+3]]], 'isSet':[for(final row in a)[for(final v in row as List)v!=null]]};
      final before=jsonEncode(b),s=PuppetKeySample685.read(xs,ys,b,2,axis);
      for(var x=0;x<xs.length;x++){for(var y=0;y<ys.length;y++){
        final expected=(c['expected'][x][y] as num).toDouble(),v=s.sample((x,x,0.0),(y,y,0.0));
        expect(v[0],closeTo(expected,.00003));expect(v[1],closeTo(-2*expected+3,.00006));
      }}
      expect(jsonEncode(b),before);
    }
  });
  test('linear nearest step cubic use upstream weights and clamp edges',(){
    final b={'values':[[0.0],[10.0],[0.0],[20.0]],'isSet':[[true],[true],[true],[true]]};
    for(final (mode,expected) in [('Linear',7.5),('Nearest',10.0),('Step',10.0),('Cubic',8.203125)]){
      final s=PuppetKeySample685.read([0,.25,.5,1],[0],{...b,'interpolate_mode':mode},1,(v)=>[(v as num).toDouble()]);
      expect(s.sample((1,2,.25),(0,0,0.0)).single,closeTo(expected,1e-9));
      expect(s.sample((3,3,0.0),(0,0,0.0)).single,20);
    }
  });
  test('unset mesh key adopts sampled value only when authored',(){
    final a=fixture().addParameter608(xy:false,signed:true);
    const l=PuppetKey609(0,0,0),m=PuppetKey609(0,1,0),r=PuppetKey609(0,2,0);
    final b=r.write(l.write(a,1,List.filled(8,2.0)),1,List.filled(8,6.0)),before=b.encode();
    expect(m.resolvedOffsets685(b,1),List.filled(8,4.0));
    final p=PuppetPose606.evaluate(b,{0:(.5,0.0)});expect(p.unsupported,0);expect(p.document.parts[1].vertices[0],a.parts[1].vertices[0]+4);
    final c=m.moveResolved685(b,1,0,1,0);expect(m.offsets(c,1).take(2),[5,4]);expect(b.encode(),before);expect(c.tail,b.tail);
    expect(c.parameters[0]['bindings'][0]['isSet'][1][0],true);
  });
  test('sparse Grid and Path accepted in live admission and pose',(){
    for(final a in [grid641(),path641(false),path641(true)]){
      final key=const PuppetKey609(0,1,0),b=key.write(a,1,List.filled(PuppetKey609.coordinateCount(a.parts[1]),0.0),unset:true);
      final c=PuppetKeyTools611.interpolation(b,key,1,'Cubic');
      expect(NijiLiveRig641.validate(c).grids+NijiLiveRig641.validate(c).paths,1);
      expect(PuppetPose606.evaluate(c,{0:(.25,0.0)}).unsupported,0);
      expect(c.parameters[0]['bindings'][0]['isSet'][1][0],false);
    }
  });
  test('malformed authored payload is rejected; empty binding is neutral',(){
    final b={'values':[[null],[null]],'isSet':[[false],[false]]};
    List<double> decode(dynamic v)=>[(v as num).toDouble()];
    expect(PuppetKeySample685.read([0,1],[0],b,1,decode,neutral:1).sample((0,1,.5),(0,0,0.0)),[1]);
    expect(()=>PuppetKeySample685.read([0,1],[0],{...b,'isSet':[[false],[1]]},1,decode),throwsFormatException);
    expect(()=>PuppetKeySample685.read([0,1],[0],{...b,'isSet':[[true],[false]]},1,(_)=>[double.nan]),throwsFormatException);
  });
}
