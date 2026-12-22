import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_sparse684.dart';
import 'package:avs_next/puppet_bone_refresh681.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'niji681_test.dart' show driven;

void main(){
  test('sparse solver matches 128 supplied nicxlive scalar oracle grids',(){
    final cases=jsonDecode(File('test/niji684_oracle.json').readAsStringSync()) as List;
    expect(cases.length,128);
    for(final c in cases){
      List<double> axis(dynamic v)=>(v as List).map((n)=>(n as num).toDouble()).toList();
      final raw=(c['authored'] as List).map((r)=>(r as List).map((v)=>v==null?null:(v as num).toDouble()).toList()).toList();
      final before=jsonEncode(raw),out=PuppetSparse684.resolve(axis(c['x']),axis(c['y']),raw);
      for(var x=0;x<out.length;x++){for(var y=0;y<out[x].length;y++){
        expect(out[x][y],closeTo((c['expected'][x][y] as num).toDouble(),0.00002));
      }}
      expect(jsonEncode(raw),before);
    }
  });
  test('invalid or empty sparse drivers are refused',(){
    expect(()=>PuppetSparse684.resolve([0,1],[0],[[null],[null]]),throwsFormatException);
    expect(()=>PuppetSparse684.resolve([0,0],[0],[[0],[1]]),throwsFormatException);
    expect(()=>PuppetSparse684.resolve([0],[0],[[double.nan]]),throwsFormatException);
  });
  test('sparse driver flags survive refresh and automatic update',(){
    final d=driven(sparse:true),before=d.encode();
    final (out,_)=PuppetBoneRefresh681.refresh(d,3,0);
    expect(out.parameters[0]['bindings'][0],d.parameters[0]['bindings'][0]);
    expect(const PuppetKey609(0,2,0).offsets(out,1),const PuppetKey609(0,1,0).offsets(out,1));
    expect(PuppetPose606.evaluate(out,{0:(1.0,0.0)}).unsupported,0);
    final changed=out.changed(4,(r)=>r['lockTranslation']=true);
    final updated=PuppetBoneRefresh681.autoRefresh683(out,changed,3);
    expect(updated.parameters[0]['bindings'][0],d.parameters[0]['bindings'][0]);
    expect(d.encode(),before);
  });
}
