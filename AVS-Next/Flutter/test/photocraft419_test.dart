import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photo_layer_transform.dart';
import 'package:avs_next/photo_bicubic416.dart';
import 'package:avs_next/photocraft_styles.dart';
import 'package:avs_next/photocraft_effect.dart';

void main(){
  test('selected pixels mirror around selection pivot, inverse and repeat',(){
    const t=PhotoLayerTransform(x:.15,y:-.12,sx:1.7,sy:.7,rotation:34);
    const a=Offset(210,175),d=Offset(19,31);
    for(final horizontal in [true,false]){
      final f=t.flippedPixels(a,horizontal:horizontal);
      final q=a+Offset(horizontal?-d.dx:d.dx,horizontal?d.dy:-d.dy);
      expect((f.forward(a)-t.forward(a)).distance,lessThan(1e-9));
      expect((f.forward(a+d)-t.forward(q)).distance,lessThan(1e-9));
      expect((f.inverse(f.forward(a+d))-(a+d)).distance,lessThan(1e-9));
      final g=f.flippedPixels(a,horizontal:horizontal);
      expect((g.forward(a+d)-t.forward(a+d)).distance,lessThan(1e-9));
      final h=f.resized(a+d,a-d,const Offset(4,5),horizontal:true,vertical:true,proportional:true);
      expect(h.sx.sign,f.sx.sign);expect(h.sy.sign,f.sy.sign);
      expect((h.forward(a-d)-f.forward(a-d)).distance,lessThan(1e-9));
    }
  });
  test('bicubic integer-aligned reflection preserves premultiplied pixels',(){
    final src=Uint8List.fromList([10,0,0,255,30,0,0,255,60,0,0,255,80,0,0,255,90,0,0,255,100,0,0,255]);
    Uint8List warp(List<double> m)=>photoWarpBicubic416({'pixels':src,'width':3,'height':2,'inverse':m,'region':<int>[0,0,3,2]});
    expect(warp(<double>[2,0,-1,0,0,1]),Uint8List.fromList([...src.sublist(8,12),...src.sublist(4,8),...src.sublist(0,4),...src.sublist(20,24),...src.sublist(16,20),...src.sublist(12,16)]));
    expect(warp(<double>[0,1,1,0,0,-1]),Uint8List.fromList([...src.sublist(12),...src.sublist(0,12)]));
  });
  test('bevel variants preserve source, create exterior within rectangle',(){
    const w=41,h=41;
    final raw=Uint8List(w*h*4),sel=Uint8List(w*h)..fillRange(0,w*h,255);
    for(var y=10;y<31;y++){for(var x=10;x<31;x++){final p=(y*w+x)*4;raw.setRange(p,p+4,[100,100,100,255]);}}
    final original=Uint8List.fromList(raw);
    Uint8List render(String style,{double strength=1})=>photoInnerBevelPixels(raw,w,h,sel,size:8,angle:180,strength:strength,settings:PhotoBevelSettings(style:style));
    final inner=render('inner'),outer=render('outer'),emboss=render('emboss'),pillow=render('pillow');
    final edge=(20*w+10)*4,ex=(20*w+9)*4,center=(20*w+20)*4;
    expect(inner[ex+3],0);expect(outer[ex+3],greaterThan(0));expect(outer[edge],100);
    expect(emboss[edge],greaterThan(100));expect(pillow[edge],emboss[edge]);
    expect(emboss[ex],greaterThan(pillow[ex]));expect(emboss[center],100);expect(outer[3],0);
    expect(raw,original);expect(render('pillow',strength:0),raw);
    sel.fillRange(0,sel.length,0);expect(render('outer'),raw);
    for(final style in ['inner','outer','emboss','pillow']){
      final r=PhotoEffectRecipe(mode:'bevel',bevel:PhotoBevelSettings(style:style));
      expect(r.valid,true);expect(PhotoEffectRecipe.fromJson(r.toJson()).bevel.style,style);
    }
    expect(const PhotoBevelSettings().toJson().containsKey('style'),false);
    expect(const PhotoBevelSettings(style:'invalid').valid,false);
  });
}
