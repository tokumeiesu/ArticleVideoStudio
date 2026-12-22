import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/photocraft_filters.dart';

void main(){
  test('legacy JSON, ordered stages, invalid nesting and stage count',(){
    final old=PhotoEffectRecipe.fromJson({'shape':'all','points':[],'feather':0,'invert':false,'mode':'tone','brightness':.2,'contrast':1,'strength':1});
    const mask=PhotoEffectRecipe(mode:'mask',shape:'rect',points:[[0,0],[.5,1]],strength:.5);
    final stack=PhotoEffectRecipe(mode:'stack',stages:[old,mask]);
    final raw=Uint8List.fromList([10,20,30,128,50,60,70,200]);
    expect(photoEffectPixels(raw,2,1,stack),[61,71,81,128,101,111,121,100]);
    expect(PhotoEffectRecipe.fromJson(stack.toJson()).toJson(),stack.toJson());
    expect(PhotoEffectRecipe(mode:'stack',stages:[stack]).valid,false);
    expect(PhotoEffectRecipe(mode:'stack',stages:List.filled(9,old)).valid,false);
    expect(raw,[10,20,30,128,50,60,70,200]);
  });
  test('Gaussian is normalized and preserves a constant field; transparent RGB cannot bleed',(){
    final k=photoGaussianKernel(2);expect(k.fold<double>(0,(a,b)=>a+b),closeTo(1,1e-10));
    expect(k,k.reversed.toList());
    const blur=PhotoEffectRecipe(mode:'blur',radius:1);
    final uniform=Uint8List.fromList(List.generate(9,(_)=>[80,140,200,128]).expand((x)=>x).toList());
    expect(photoEffectPixels(uniform,3,3,blur),uniform);
    final edge=Uint8List.fromList([255,0,0,0,0,255,0,255,255,0,0,0]);
    final b=photoEffectPixels(edge,3,1,blur);
    for(var p=0;p<3;p++){expect(b[p*4],0);expect(b[p*4+1],255);expect(b[p*4+3],greaterThan(0));}
  });
  test('noise is deterministic and preserves alpha and selection; strength zero bypasses',(){
    final raw=Uint8List.fromList([100,100,100,200,120,120,120,128]);
    const n=PhotoEffectRecipe(mode:'noise',shape:'rect',points:[[0,0],[.5,1]],mono:true,amount:80);
    final a=photoEffectPixels(raw,2,1,n);expect(photoEffectPixels(raw,2,1,n),a);expect(a[0],a[1]);expect(a[1],a[2]);expect(a[3],200);expect(a.sublist(4),raw.sublist(4));
    expect(photoEffectPixels(raw,2,1,const PhotoEffectRecipe(mode:'blur',strength:0)),raw);
  });
  test('unsharp preserves alpha and flat colors',(){
    final raw=Uint8List.fromList([50,50,50,128,50,50,50,128]);
    expect(photoEffectPixels(raw,2,1,const PhotoEffectRecipe(mode:'sharpen')),raw);
  });
}
