import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';

void main(){
  test('color overlay does not increase alpha and zero strength bypasses',(){
    final raw=Uint8List.fromList([20,40,60,128,7,8,9,0]);
    const r=PhotoEffectRecipe(mode:'colorOverlay',styleColor:0xff0000,strength:.5);
    expect(photoEffectPixels(raw,2,1,r),[138,20,30,128,7,8,9,0]);
    expect(photoEffectPixels(raw,2,1,const PhotoEffectRecipe(mode:'dropShadow',strength:0)),raw);
    expect(PhotoEffectRecipe.fromJson(r.toJson()).toJson(),r.toJson());
  });
  test('stroke uses silhouette and does not change original opaque center',(){
    final raw=Uint8List(7*7*4);final i=(3*7+3)*4;raw[i]=255;raw[i+3]=255;
    final out=photoEffectPixels(raw,7,7,const PhotoEffectRecipe(mode:'stroke',styleSize:1,stylePosition:'outside',styleColor:0x00ff00));
    expect(out.sublist(i,i+4),[255,0,0,255]);expect(out[i+7],128);expect(out[i+5],255);expect(out[3],0);
  });
  test('black then white mask brush restores only original alpha',(){
    final raw=Uint8List.fromList(List.generate(100,(_)=>[10,20,30,128]).expand((x)=>x).toList());
    const black=PhotoEffectRecipe(mode:'mask',maskDabs:[[.55,.55,.05,1,0]]);
    const white=PhotoEffectRecipe(mode:'mask',maskDabs:[[.55,.55,.05,1,0],[.55,.55,.05,1,1]]);
    expect(photoEffectPixels(raw,10,10,black)[(5*10+5)*4+3],0);
    expect(photoEffectPixels(raw,10,10,white),raw);
    expect(PhotoEffectRecipe.fromJson(white.toJson()).valid,true);
    expect(const PhotoEffectRecipe(mode:'tone',maskDabs:[[.5,.5,.01,1,0]]).valid,false);
    expect(const PhotoEffectRecipe(mode:'mask',maskDabs:[[.5,.5,.1,1,0]]).valid,false);
  });
  test('shifted shadow reaches transparent pixel; blank alpha creates no effect',(){
    final raw=Uint8List(9*9*4);raw[(4*9+4)*4+3]=255;
    const shadow=PhotoEffectRecipe(mode:'dropShadow',styleSize:1,styleDistance:2,styleAngle:180);
    final out=photoEffectPixels(raw,9,9,shadow);expect(out[(4*9+6)*4+3],greaterThan(0));
    expect(photoEffectPixels(Uint8List(9*9*4),9,9,shadow),Uint8List(9*9*4));
  });
}
