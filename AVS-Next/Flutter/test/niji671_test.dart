import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_affine659.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_path_nested671.dart';
import 'package:avs_next/puppet_pose606.dart';
import 'package:avs_next/puppet_mesh653.dart';
import 'package:avs_next/puppet_auto_physics671.dart';
import 'package:avs_next/puppet_physics637.dart';
import 'package:avs_next/puppet_physics639.dart';
import 'niji614_test.dart' as path;
import 'niji637_test.dart' as physics;

void main(){
  const key=PuppetKey609(0,1,0);
  test('three paths compose translations once, preserve bindings and send nested controls to PMDB',(){
    final original=key.write(path.fixture(),1,[2,1,2,1]);
    final nested=original.wrapOuterPath671(1).wrapOuterPath671(1);
    expect(nested.parts[3].raw,original.parts[1].raw);expect(nested.parameters,original.parameters);expect(nested.tail,original.tail);
    final d=key.write(key.write(nested,1,[3,0,3,0]),2,[4,-1,4,-1]);
    final before=d.encode();final pose=PuppetPose606.evaluate(d,{0:(.5,0.0)});
    expect(pose.unsupported,0);expect(pose.pathOffsets671.keys,[1,2,3]);expect(pose.pathCurve668.keys,[4]);
    final a=d.parts[4].vertices,b=pose.document.parts[4].vertices;
    for(var i=0;i<a.length;i+=2){expect(b[i],closeTo(a[i]+9,1e-7));expect(b[i+1],closeTo(a[i+1],1e-7));}
    final g=PuppetAffinePlanCache664().resolve(pose,d)!.single.$2;
    expect(g.grid661![3],7);
    final packet=PuppetAffinePacket659.encode(320,180,[{'texture':1,'blend':0,'geometry':g,'masks':<Map<String,dynamic>>[]}])!;
    expect(ByteData.sublistView(packet.packet(1)).getUint32(0,Endian.little),0x42444d50);
    expect(d.encode(),before);
  });
  test('unkeyed outer curve is identity; unsupported welding rejects whole nested chain',(){
    final a=key.write(path.fixture(),1,[0,2,1,4]);final b=a.wrapOuterPath671(1);
    final old=PuppetPose606.evaluate(a,{0:(.5,0.0)}),now=PuppetPose606.evaluate(b,{0:(.5,0.0)});
    expect(now.unsupported,0);for(var i=0;i<old.document.parts[2].vertices.length;i++){expect(now.document.parts[3].vertices[i],closeTo(old.document.parts[2].vertices[i],1e-7));}
    final invalid=b.changed(2,(r)=>r['welding']=[1]);expect(PuppetPathNested671.scope(invalid,2),false);
    expect(()=>key.write(invalid,2,[1,0,1,0]),throwsFormatException);
    final p=PuppetPose606.evaluate(invalid,{0:(.5,0.0)});expect(p.unsupported,greaterThan(0));expect(p.pathCurve668,isEmpty);expect(p.document.parts[3].vertices,invalid.parts[3].vertices);
  });
  test('anchored material physics creates complete 3x3 deform keys and live driver',(){
    final coarse=physics.fixture();expect(()=>PuppetAutoPhysics671.create(coarse,1,'hair'),throwsFormatException);
    final a=coarse.subdivide(1).subdivide(1),before=a.encode();final b=PuppetAutoPhysics671.create(a,1,'hair');
    expect(b.parameters.length,1);expect(b.parameters[0]['is_vec2'],true);expect(b.parts[1].vertices,a.parts[1].vertices);expect(b.tail,a.tail);expect(a.encode(),before);
    expect(PuppetPhysics637.target(b,b.parts.last),0);expect(PuppetPhysics637.read(b.parts.last).frequency,1.7);
    expect(PuppetKey609(0,1,1).offsets(b,1).every((v)=>v==0),true);
    final o=PuppetKey609(0,2,1).offsets(b,1);expect(o.any((v)=>v.abs()>1e-7),true);expect(o[0],0);expect(o[1],0);
    final session=PuppetPhysicsSession639(b);expect(session.activeCount,1);final live=session.step({0:(.5,.5)},1/60);expect(live.unsupported,0);expect(session.runtimeIssues,isEmpty);
    expect(PuppetAutoPhysics671.allowed(b,1),false);expect(PuppetDocument.parse(b.encode()).tail,a.tail);
  });
  test('one and two end weighting protect fixed anchors',(){
    expect(PuppetAutoPhysics671.weight(0,false),0);expect(PuppetAutoPhysics671.weight(1,false),1);expect(PuppetAutoPhysics671.weight(0,true),0);expect(PuppetAutoPhysics671.weight(1,true),0);expect(PuppetAutoPhysics671.weight(.5,true),closeTo(1,1e-9));
  });
}
