import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_bone625.dart';
import 'package:avs_next/puppet_depth619.dart';
import 'package:avs_next/puppet_depth_view620.dart';
import 'package:avs_next/inp2_codec733.dart';
import 'niji641_test.dart' as live;

PuppetDocument _rigged735() {
  var doc=live.grid641();
  doc=PuppetBone625.addRoot(doc,0);
  final rig=doc.parts.last.index;
  doc=PuppetBone625.standard(doc,rig);
  final bone=PuppetBone625.bones(doc,rig).first;
  return PuppetBone625.link(doc,rig,1,bone.index);
}

void main() {
  test('Depth Edit resolves the linked rig into target-local 3D endpoints', () {
    final doc=_rigged735();
    final bones=PuppetDepthBonePoint620.read(doc,1);
    expect(bones,hasLength(19));
    final rig=doc.parts.lastWhere((p)=>p.raw['type']=='DepthRigRoot');
    final first=PuppetBone625.bones(doc,rig.index).first;
    final projected=bones.firstWhere((b)=>b.index==first.index);
    expect(projected.head,PuppetBone625.head(first));
    expect(projected.tail,PuppetBone625.tail(first));
    expect(projected.rigDelta(const Offset(3,-2),4),[3.0,-2.0,4.0]);
  });

  test('orthographic XY and Z drag inverses match the viewport projection', () {
    final cage=PuppetDepthCage620([const Offset(-100,-100),const Offset(100,-100),const Offset(-100,100),const Offset(100,100)],[(0,1),(0,2),(1,3),(2,3)],[0,0,0,0]);
    final frame=PuppetDepthProjection620(.6,.45,const Size(640,480),cage,1.25);
    const xy=Offset(13.5,-7.25);
    final xyPixels=frame.screen(xy,0)-frame.screen(Offset.zero,0);
    final recovered=frame.boneXYDelta(xyPixels);
    expect(recovered.dx,closeTo(xy.dx,1e-8));
    expect(recovered.dy,closeTo(xy.dy,1e-8));
    const z=8.75;
    final zPixels=frame.screen(Offset.zero,z/frame.depthUnit)-frame.screen(Offset.zero,0);
    expect(frame.boneZDelta(zPixels),closeTo(z,1e-8));
    final edgeOn=PuppetDepthProjection620(0,0,const Size(640,480),cage,1);
    expect(()=>edgeOn.boneZDelta(const Offset(0,10)),throwsFormatException);
    final xyEdgeOn=PuppetDepthProjection620(math.pi/2,.45,const Size(640,480),cage,1);
    expect(()=>xyEdgeOn.boneXYDelta(const Offset(10,10)),throwsFormatException);
  });

  test('DepthBone and depth editing preserve INP1 vendor extensions', () {
    const name='com.inochi2d.inochi-session.bindings';
    final bytes=Uint8List.fromList([0,1,2,127,255]);
    var doc=live.grid641().replaceTrackingExtension680(name,bytes);
    doc=PuppetBone625.addRoot(doc,0);
    final rig=doc.parts.last.index;
    doc=PuppetBone625.standard(doc,rig);
    final bone=PuppetBone625.bones(doc,rig).first;
    expect(PuppetBone625.canBone(doc,bone.index),isTrue);
    doc=PuppetBone625.rest(doc,bone.index,'restHead',2,17.0);
    doc=PuppetDepth619.write(doc,1,List<double>.filled(PuppetDepth619.count(doc.parts[1]),.25));
    expect(doc.extensions[name],orderedEquals(bytes));
    expect(doc.parts.firstWhere((p)=>p.index==bone.index).raw['restHead'][2],17.0);
  });

  test('unknown vendor extensions remain protected while known tracking data is editable', () {
    final bytes=Uint8List.fromList([1,3,5,7]);
    final source=live.grid641();
    final encoded=Inp2Codec733.encode(source.root,source.textures,source.textureFormats,{'vendor.example.unknown':bytes},bigEndian:false);
    final doc=PuppetDocument.parse(encoded);
    expect(PuppetDepth619.editable(doc,1),isFalse);
    expect(PuppetBone625.editable(doc),isFalse);
    expect(()=>PuppetBone625.addRoot(doc,0),throwsFormatException);
    expect(doc.extensions['vendor.example.unknown'],orderedEquals(bytes));
  });

  test('DepthBone and depth editing preserve big-endian INP2 vendor extensions', () {
    final bytes=Uint8List.fromList([9,8,7,6,5]);
    final source=live.grid641();
    final encoded=Inp2Codec733.encode(source.root,source.textures,source.textureFormats,{'com.inochi2d.inochi-session.bindings':bytes},bigEndian:true);
    var doc=PuppetDocument.parse(encoded);
    expect(doc.inp2BigEndian,isTrue);
    doc=PuppetBone625.addRoot(doc,0);
    final rig=doc.parts.last.index;
    doc=PuppetBone625.standard(doc,rig);
    final bone=PuppetBone625.bones(doc,rig).first;
    doc=PuppetBone625.rest(doc,bone.index,'restTail',2,-11.0);
    doc=PuppetDepth619.write(doc,1,List<double>.filled(PuppetDepth619.count(doc.parts[1]),-.5));
    expect(doc.inp2BigEndian,isTrue);
    expect(doc.extensions['com.inochi2d.inochi-session.bindings'],orderedEquals(bytes));
    final roundTrip=PuppetDocument.parse(doc.encode());
    expect(roundTrip.inp2BigEndian,isTrue);
    expect(roundTrip.extensions['com.inochi2d.inochi-session.bindings'],orderedEquals(bytes));
  });
}
