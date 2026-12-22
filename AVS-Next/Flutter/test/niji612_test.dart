import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mirror612.dart';
import 'package:avs_next/puppet_edge612.dart';
PuppetDocument fixture()=>PuppetDocument.empty('rig').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20);
void main(){
 test('bilinear row-major and boundary clamp',(){final g=PuppetGridDeformer612([0,10],[0,20]);final v=<double>[0,0,2,0,0,4,2,4];expect(g.sample(v,5,10),(1.0,2.0));expect(g.sample(v,15,-5),(2.0,0.0));});
 test('static grid key edits and child preview do not modify authored mesh',(){final a=fixture().addParameter608(xy:false,signed:true).changed(0,(r){r.addAll({'type':'GridDeformer','grid_axis_x':[-5,5],'grid_axis_y':[-10,10],'formation':'Bilinear','dynamic':false});});const key=PuppetKey609(0,1,0);final b=key.write(a,0,[2,3,2,3,2,3,2,3]);final result=PuppetPose606.evaluate(b,{0:(.5,0.0)});expect(result.unsupported,0);expect(result.document.parts[1].vertices.take(2),[-3,-7]);expect(b.parts[1].vertices,a.parts[1].vertices);expect(b.tail,a.tail);final dynamicGrid=b.changed(0,(r)=>r['dynamic']=true);expect(PuppetPose606.evaluate(dynamicGrid,{0:(.5,0.0)}).unsupported,0);final locked=dynamicGrid.changed(1,(r)=>r['lockToRoot']=true);expect(PuppetPose606.evaluate(locked,{0:(.5,0.0)}).unsupported,1);});
 test('mirror and symmetric offsets preserve original geometry',(){final a=fixture().addParameter608(xy:false,signed:true);const key=PuppetKey609(0,1,0);final b=key.write(a,1,[2,4,0,0,6,8,0,0]);final c=PuppetMirror612.apply(b,key,1,'symmetrize');expect(key.offsets(c,1),[-2,6,0,0,2,6,0,0]);expect(key.offsets(PuppetMirror612.apply(b,key,1,'mirrorX'),1).take(2),[-2,4]);expect(c.parts[1].vertices,a.parts[1].vertices);expect(c.tail,a.tail);});
 test('flip shared diagonal, preserve UV and vertex positions',(){final a=fixture();final b=PuppetEdge612.flip(a,1,1,2);expect(b.parts[1].indices.toSet(),{0,1,2,3});expect(b.parts[1].indices.where((v)=>v==0).length,2);expect(b.parts[1].indices.where((v)=>v==3).length,2);expect(b.parts[1].vertices,a.parts[1].vertices);expect(b.parts[1].mesh!['uvs'],a.parts[1].mesh!['uvs']);expect(()=>PuppetEdge612.flip(a,1,0,1),throwsFormatException);});
}
