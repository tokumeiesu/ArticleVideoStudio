import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/image_canvas.dart';
import 'package:avs_next/photocraft_retouch.dart';

void main(){
  Uint8List? run(List<int> pixels,List<int> coverage,{int dx=-1,int dy=0,int w=4,int h=1,double opacity=1,bool heal=false})=>photoRetouch({'pixels':Uint8List.fromList(pixels),'coverage':Uint8List.fromList(coverage),'width':w,'height':h,'dx':dx,'dy':dy,'opacity':opacity,'heal':heal});
  test('clone samples immutable pre-stroke pixels even when source overlaps',(){
    final p=[200,0,0,255, 0,200,0,255, 0,0,200,255, 0,0,0,255];
    expect(run(p,[0,255,255,255]),[200,0,0,255,200,0,0,255,0,200,0,255,0,0,200,255]);
    expect(run(p,[0,0,0,0]),isNull);
    expect(run(p,[255,0,0,0]),isNull);
    expect(run(p,[0,255,0,0],opacity:.5)!.sublist(4,8),[100,100,0,255]);
  });
  test('source transparency and selection coverage',(){
    final p=[200,0,0,0, 0,200,0,255, 0,0,200,255, 0,0,0,0];
    expect(run(p,[0,255,0,0]),isNull);
    expect(run(p,[0,0,0,128])!.sublist(12),[0,0,200,128]);
  });
  test('normal healing matches constant destination boundary',(){
    final p=<int>[];for(var y=0;y<5;y++){for(var x=0;x<9;x++){final v=x<4?40:180;p.addAll([v,v,v,255]);}}
    final mask=List<int>.filled(45,0);mask[2*9+6]=255;
    expect(run(p,mask,w:9,h:5,dx:-5,heal:true),isNull);
    expect(run(p,mask,w:9,h:5,dx:-5)!.sublist((2*9+6)*4,(2*9+6)*4+4),[40,40,40,255]);
  });
  test('retouch source is scoped to project and layer, no brush fallback',(){
    final c=RasterControls();addTearDown(c.dispose);c.tool('clone');expect(c.brushTool,false);expect(c.cloneAligned,true);expect(c.healAligned,false);c.setRetouchSource('layer',const Offset(.4,.5));c.cloneOffset=const Offset(.1,0);c.resetProject();expect(c.retouchSource,isNull);expect(c.cloneOffset,isNull);c.tool('heal');expect(c.retouchTool,true);expect(c.brushTool,false);
  });
}
