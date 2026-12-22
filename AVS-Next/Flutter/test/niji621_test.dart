import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_depth_tools621.dart';
import 'package:avs_next/puppet_depth_view620.dart';
void main(){
  test('Ring samples and falloff',(){
    final out=PuppetDepthTools621.ring(const [Offset(0,0),Offset(5,0),Offset(10,0),Offset(5,2),Offset(11,0)],[0,0,0,0,0],Offset.zero,const Offset(10,0),amount:1,width:2,hardness:2);
    expect(out,[0,1,0,.111,0]);
  });
  test('Plane automatic target and boundary weighting',(){
    final out=PuppetDepthTools621.plane(const [Offset.zero,Offset(10,0),Offset(12,0),Offset(20,0)],[0,0,1,5],Offset.zero,radiusX:10,radiusY:10,angle:0,target:0,strength:1);
    expect(out,[1,.45,1,5]);
  });
  test('Normalized depth projection remains invertible',(){
    final c=PuppetDepthCage620(const [Offset.zero,Offset(100,100)],[(0,1)],[0,1]);
    final p=PuppetDepthProjection620(.6,.45,const Size(400,300),c,1);
    expect(p.depthUnit,closeTo(100*.42/2.9,1e-10));
    expect(p.depthDelta(p.screen(Offset.zero,2)-p.screen(Offset.zero,0)),closeTo(2,1e-9));
  });
  test('Invalid ring endpoints rejected',(){
    expect(()=>PuppetDepthTools621.ring(const [Offset.zero],[0],Offset.zero,Offset.zero,amount:1,width:2,hardness:2),throwsFormatException);
  });
}
