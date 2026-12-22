import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_depth619.dart';
import 'package:avs_next/puppet_depth_bake622.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
PuppetDocument fixture()=>PuppetDocument.empty('rig').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20);
void main(){
  test('zero rotation identity; stored depth projects with viewport sign',(){
    const pts=[Offset(-10,0),Offset(10,0)];
    expect(PuppetDepthBake622.offsets(pts,[0,1],yaw:0,pitch:0),[0,0,0,0]);
    final v=PuppetDepthBake622.offsets(pts,[0,1],yaw:math.pi/2,pitch:0);
    expect(v[0],closeTo(10,1e-9));expect(v[2],closeTo(-10-20*.42/2.9,1e-9));
  });
  test('bake Grid key changes actual pose and preserves original model and tail',(){
    final a=PuppetDepth619.write(fixture().wrapGrid613(1,1).addParameter608(xy:false,signed:true),1,[0,1,0,1]);
    const k=PuppetKey609(0,2,0),other=PuppetKey609(0,0,0);
    final b=other.write(a,1,List.filled(8,0.0));
    final c=PuppetDocument.parse(PuppetDepthBake622.write(b,k,1,yaw:.4,pitch:.1).encode());
    expect(k.offsets(c,1),isNot(k.offsets(b,1)));expect(other.offsets(c,1),other.offsets(b,1));expect(c.tail,b.tail);expect(c.parts[2].vertices,b.parts[2].vertices);expect(PuppetDepth619.read(c.parts[1]),[0,1,0,1]);
    final posed=PuppetPose606.evaluate(c,{0:(1.0,0.0)});expect(posed.unsupported,0);expect(posed.document.parts[2].vertices,isNot(c.parts[2].vertices));
    expect(()=>PuppetDepthBake622.write(c,k,1,yaw:0,pitch:0),throwsFormatException);
    expect(k.offsets(PuppetDepthBake622.write(c,k,1,yaw:0,pitch:0,replace:true),1),List.filled(8,0.0));
  });
  test('static Path support; unsupported extensions blocked',(){
    final a=PuppetDepth619.write(fixture().wrapPath616(1,3).addParameter608(xy:true,signed:true),1,[0,1,0]);
    const k=PuppetKey609(0,2,2);
    final b=PuppetDepthBake622.write(a,k,1,yaw:.2,pitch:.1);
    expect(k.offsets(b,1).length,6);expect(PuppetPose606.evaluate(b,{0:(1.0,1.0)}).unsupported,0);
    expect(PuppetDepthBake622.allowed(a.changed(1,(r)=>r['depthOps']=[]),1),false);
  });
  test('invalid input rejected',(){expect(()=>PuppetDepthBake622.offsets(const [Offset.zero],[double.nan],yaw:0,pitch:0),throwsFormatException);});
}
