import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_grid611.dart';
import 'package:avs_next/puppet_key_tools611.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
PuppetDocument fixture()=>PuppetDocument.empty('rig').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20);
void main(){
 test('rectangular grid preserves UV mapping, topology and texture payload',(){final a=fixture(),b=PuppetGrid611.create(a,1,3,4);expect(b.parts[1].vertices.length,40);expect(b.parts[1].indices.length,72);expect(b.parts[1].vertices.take(2),[-5,-10]);expect(b.parts[1].vertices.skip(38),[5,10]);expect(puppetNumbers(b.parts[1].mesh!['uvs']).skip(38),[1,1]);expect(b.tail,a.tail);expect(PuppetGrid611.allowed(b,1),false);});
 test('bounded key fill uses nonuniform axis and retains explicit keys',(){final a=fixture().addParameter608(xy:false,signed:true).editRoot((r)=>r['param'][0]['axis_points'][0]=[0,.25,1]);const left=PuppetKey609(0,0,0),middle=PuppetKey609(0,1,0),right=PuppetKey609(0,2,0);final b=right.move(left.move(a,1,0,2,4),1,0,10,12);final c=PuppetKeyTools611.fill(b,middle,1);expect(middle.offsets(c,1).take(2),[4,6]);expect(left.offsets(c,1),left.offsets(b,1));expect(right.offsets(c,1),right.offsets(b,1));expect(c.tail,a.tail);expect(PuppetKeyTools611.invert(c,middle,1).parameters[0]['bindings'][0]['values'][1][0][0],[-4,-6]);expect(PuppetGrid611.allowed(c,1),false);});
 test('nearest mode chooses single defined key and does not require adjacent key',(){final a=fixture().addParameter608(xy:false,signed:true);const key=PuppetKey609(0,0,0);final b=key.move(a,1,0,3,2);final c=PuppetKeyTools611.interpolation(b,key,1,'Nearest');final pose=PuppetPose606.evaluate(c,{0:(.1,0.0)});expect(pose.unsupported,0);expect(pose.document.parts[1].vertices[0],a.parts[1].vertices[0]+3);final other=PuppetPose606.evaluate(c,{0:(.4,0.0)});expect(other.unsupported,0);expect(other.document.parts[1].vertices[0],a.parts[1].vertices[0]+3);});
 test('fill does not extrapolate or overwrite',(){final a=fixture().addParameter608(xy:false,signed:true);const key=PuppetKey609(0,1,0);final b=key.move(a,1,0,3,0);expect(identical(PuppetKeyTools611.fill(b,key,1),b),true);});
}
