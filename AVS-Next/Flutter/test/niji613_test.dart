import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_grid_deformer612.dart';
import 'package:avs_next/puppet_grid_edit613.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh610.dart';
PuppetDocument fixture()=>PuppetDocument.empty('rig').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20);
void main(){
 test('wrap preserves world geometry, UUID, texture, and sibling order',(){final a=fixture().changed(1,(r){r['transform']['trans']=[8.0,2.0,0.0];r['transform']['rot']=[0.0,0.0,.25];});final b=PuppetDocument.parse(a.wrapGrid613(1,2).encode());expect(b.parts[1].raw['type'],'GridDeformer');expect(b.parts[2].parent,1);expect(b.parts[2].raw['uuid'],a.parts[1].raw['uuid']);expect(b.parts[2].worldVertices,a.parts[1].worldVertices);expect(b.tail,a.tail);expect(PuppetGridDeformer612.read(b.parts[1]).coordinateCount,18);});
 test('grid drag writes only selected offset and updates child after commit',(){final a=fixture().wrapGrid613(1,1).addParameter608(xy:false,signed:true);const k=PuppetKey609(0,1,0);final b=PuppetGridEdit613.move(a,k,1,0,const Offset(2,3));expect(k.offsets(b,1),[2,3,0,0,0,0,0,0]);expect(k.offsets(a,1),List.filled(8,0));final p=PuppetPose606.evaluate(b,{0:(.5,0.0)});expect(p.unsupported,0);expect(p.document.parts[2].vertices.take(2),[-3,-7]);expect(a.parts[2].vertices,b.parts[2].vertices);});
 test('world frame inverse and circle brush',(){final a=fixture().wrapGrid613(1,1);final f=PuppetGridFrame613(a.parts[1],const Size(600,400),PuppetGridFrame613.world(a));final v=f.localDelta(f.screen(3,4)-f.screen(1,1));expect(v.dx,closeTo(2,1e-9));expect(v.dy,closeTo(3,1e-9));expect(PuppetMesh610.circleWeight(0,40),1);expect(PuppetMesh610.circleWeight(10,40),.75);expect(PuppetMesh610.circleWeight(50,40),0);});
 test('grid wrapping refuses rigged and unsupported parts',(){final a=fixture().addParameter608(xy:false,signed:true);final b=const PuppetKey609(0,1,0).write(a,1,List.filled(8,0.0));expect(b.canWrapGrid613(1),false);expect(()=>b.wrapGrid613(1,2),throwsFormatException);expect(a.canWrapGrid613(0),false);});
}
