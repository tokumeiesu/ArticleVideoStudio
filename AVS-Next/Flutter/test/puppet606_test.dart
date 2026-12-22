import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_tga606.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/workspace_contract.dart';

void main(){
  test('single editor workspace contains only three docks',(){expect(workspaceDefaults['2Dモデリング'],['素材プール','2Dモデリング','タイムライン']);expect(defaultWorkspaceTree('2Dモデリング')!.names.toSet(),workspaceDefaults['2Dモデリング']!.toSet());expect(isPriorPuppetDefault606(['2Dパーツ階層','2Dメッシュ','2Dパラメータ','2Dモデルキャンバス','タイムライン'],null),isTrue);});
  test('new INX model and PNG part addition preserve old texture and node identity',(){final png=Uint8List.fromList([137,80,78,71,13,10,26,10]);final empty=PuppetDocument.empty('test');final a=empty.appendImage(0,'A',png,10,20);final b=a.appendImage(0,'B',png,20,10);expect(b.parts.length,3);expect(b.parts[1].raw['uuid'],a.parts[1].raw['uuid']);expect(b.textures.first,a.textures.first);expect(b.textureFormats,[0,0]);expect(PuppetDocument.parse(b.encode()).parts[2].textureIndex,1);expect(b.changed(1,(p)=>p['enabled']=false).parts[1].opacity,0);});
  test('TGA RLE, premultiplied alpha and truncated packets',(){final h=Uint8List(18);h[2]=10;h[12]=2;h[14]=1;h[16]=32;h[17]=32;final b=Uint8List.fromList([...h,129,10,20,30,128]);expect(PuppetTga606.decode(b).rgba,[15,10,5,128,15,10,5,128]);expect(()=>PuppetTga606.decode(Uint8List.fromList([...h,130,10,20,30,128])),throwsFormatException);});
  test('linear deformation interpolation changes preview only',(){final png=Uint8List.fromList([137,80,78,71,13,10,26,10]);final model=PuppetDocument.empty('test').appendImage(0,'A',png,10,10);final id=model.parts[1].raw['uuid'];final d=model.editRoot((r){r['param']=[{'name':'x','min':[-1,0],'max':[1,1],'defaults':[0,0],'is_vec2':false,'axis_points':[[0,1],[0]],'bindings':[{'node':id,'param_name':'deform','interpolate_mode':'Linear','isSet':[[true],[true]],'values':[[List.filled(8,0)],[List.filled(8,4)]]}]}];});final pose=PuppetPose606.evaluate(d,{0:(.5,0.0)});expect(pose.unsupported,0);expect(pose.document.parts[1].vertices[0],d.parts[1].vertices[0]+2);expect(d.parts[1].vertices,model.parts[1].vertices);expect(identical(pose.document.textures,d.textures),isTrue);});
}
