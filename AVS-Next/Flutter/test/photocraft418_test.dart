import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/photocraft_styles.dart';

void main(){
  test('fractional tent retains zero-extended intermediate edge taps',(){
    final v=photoBevelTent(Float32List.fromList([1]),1,1,2);
    expect(v.single,closeTo(.140625,1e-7)); // (0.5^2 + 2*0.25^2)^2
    final a=photoBevelTent(Float32List.fromList([0,0,1,0,0]),5,1,2);
    expect(a[2],closeTo(.140625,1e-7));
    expect(a[1],closeTo(.09375,1e-7));
    expect(a[0],closeTo(.0234375,1e-7));
    expect(a[0],a[4]);expect(a[1],a[3]);
  });
  test('smooth inner bevel shades edges, keeps flat centre and all alpha',(){
    const w=31,h=31;
    final raw=Uint8List(w*h*4);
    for(var y=3;y<28;y++){for(var x=3;x<28;x++){
      final i=(y*w+x)*4;raw.setRange(i,i+4,[100,100,100,255]);
    }}
    raw.setRange(0,4,[255,12,99,0]);
    final original=Uint8List.fromList(raw);
    const r=PhotoEffectRecipe(mode:'bevel',styleSize:5,styleAngle:180);
    final out=photoEffectPixels(raw,w,h,r);
    expect(raw,original);expect(out.sublist(0,4),original.sublist(0,4));
    for(var i=3;i<raw.length;i+=4){expect(out[i],raw[i]);}
    final left=(15*w+3)*4,right=(15*w+27)*4,centre=(15*w+15)*4;
    expect(out[left],greaterThan(100));expect(out[right],lessThan(100));expect(out[centre],100);
    final down=photoEffectPixels(raw,w,h,const PhotoEffectRecipe(mode:'bevel',styleSize:5,styleAngle:180,bevel:PhotoBevelSettings(up:false)));
    expect(down[left],lessThan(100));expect(down[right],greaterThan(100));
    expect(photoEffectPixels(raw,w,h,const PhotoEffectRecipe(mode:'bevel',strength:0)),raw);
    expect(photoEffectPixels(raw,w,h,const PhotoEffectRecipe(mode:'bevel',bevel:PhotoBevelSettings(depth:0))),raw);
    final mask=Uint8List(w*h);
    expect(photoInnerBevelPixels(raw,w,h,mask,size:5,angle:180,strength:1,settings:const PhotoBevelSettings()),raw);
  });
  test('bevel recipe roundtrip, stack and legacy records',(){
    const b=PhotoBevelSettings(depth:2.5,altitude:60,soften:2,up:false,highlightColor:0xffcc99,shadowColor:0x112233,highlightOpacity:.3,shadowOpacity:.6);
    const r=PhotoEffectRecipe(mode:'bevel',bevel:b);
    const stack=PhotoEffectRecipe(mode:'stack',stages:[PhotoEffectRecipe(mode:'tone'),r]);
    expect(PhotoEffectRecipe.fromJson(stack.toJson()).toJson(),stack.toJson());
    expect(const PhotoEffectRecipe(mode:'tone').toJson().containsKey('bevel'),false);
    expect(const PhotoEffectRecipe(mode:'bevel',bevel:PhotoBevelSettings(depth:11)).valid,false);
    expect(()=>PhotoEffectRecipe.fromJson(r.toJson()..remove('bevel')),throwsFormatException);
  });
}
