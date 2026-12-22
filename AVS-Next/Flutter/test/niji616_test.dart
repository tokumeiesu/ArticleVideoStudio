import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_document.dart';
import 'package:avs_next/puppet_path614.dart';
import 'package:avs_next/puppet_keys609.dart';
import 'package:avs_next/puppet_pose606.dart';
PuppetDocument fixture()=>PuppetDocument.empty('path').appendImage(0,'Part',Uint8List.fromList([137,80,78,71,13,10,26,10]),10,20);
void main(){
 test('wrap preserves world vertices, uuid and texture bytes',(){final a=fixture(),b=PuppetDocument.parse(a.wrapPath616(1,3).encode());expect(b.parts[1].raw['type'],'PathDeformer');expect(b.parts[2].raw['uuid'],a.parts[1].raw['uuid']);expect(b.parts[2].worldVertices,a.parts[1].worldVertices);expect(b.tail,a.tail);expect(PuppetPath614.read(b.parts[1]).spline,true);});
 test('Spline interpolates knots and final point',(){final p=[const Offset(0,0),const Offset(2,4),const Offset(4,0)];expect(PuppetPath614.evaluate(p,.5,spline:true),p[1]);expect(PuppetPath614.evaluate(p,1,spline:true),p[2]);expect(PuppetPath614.tangent(p,.5,Offset.zero,spline:true),const Offset(1,0));});
 test('Spline translation through actual pose evaluator',(){final a=fixture().wrapPath616(1,3).addParameter608(xy:false,signed:true),k=const PuppetKey609(0,1,0);final b=k.write(a,1,[3,4,3,4,3,4]);final pose=PuppetPose606.evaluate(b,{0:(.5,0.0)});expect(pose.unsupported,0);final original=a.parts[2].vertices,warped=pose.document.parts[2].vertices;for(var i=0;i<original.length;i+=2){expect(warped[i],closeTo(original[i]+3,1e-7));expect(warped[i+1],closeTo(original[i+1]+4,1e-7));}expect(b.parts[2].vertices,original);expect(b.canChangePathCurve616(1),false);});
 test('curve change before rigging',(){final a=fixture().wrapPath616(1,4);final b=a.changePathCurve616(1,false);expect(PuppetPath614.read(b.parts[1]).spline,false);expect(b.parts[2].worldVertices,a.parts[2].worldVertices);});
}
