import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/photocraft_live_gradient.dart';

void main(){
  test('classic linear ramp, selection and alpha are preserved',(){
    final raw=Uint8List(16);
    const r=PhotoEffectRecipe(mode:'gradientFill',styleAngle:0);
    expect(photoEffectPixels(raw,4,1,r),[0,0,0,255,64,64,64,255,128,128,128,255,191,191,191,255]);
    const selected=PhotoEffectRecipe(mode:'gradientFill',styleAngle:0,shape:'rect',points:[[0,0],[.5,1]]);
    expect(photoEffectPixels(raw,4,1,selected).sublist(8),raw.sublist(8));
    expect(raw,Uint8List(16));
  });
  test('overlay changes RGB only, never fills transparent pixels',(){
    final raw=Uint8List.fromList([0,0,0,128,0,0,0,0]);
    const r=PhotoEffectRecipe(mode:'gradientOverlay',styleColor:0xff0000,gradientTo:0xff0000,styleAngle:0);
    expect(photoEffectPixels(raw,2,1,r),[255,0,0,128,0,0,0,0]);
  });
  test('reverse, shape, offset, scale and stop opacity persist',(){
    for(final shape in photoGradientShapes){
      final r=PhotoEffectRecipe(mode:'gradientFill',gradientShape:shape,gradientScale:.7,gradientX:.2,gradientY:-.3,gradientReverse:true,gradientEndOpacity:.5,gradientTo:0x123456);
      expect(r.valid,true);
      expect(PhotoEffectRecipe.fromJson(r.toJson()).toJson(),r.toJson());
      final a=PhotoGradientSampler(15,7,shape,45,.7,false,.2,-.3),b=PhotoGradientSampler(15,7,shape,45,.7,true,.2,-.3);
      for(var y=0;y<7;y++){for(var x=0;x<15;x++){expect(a.at(x,y)+b.at(x,y),closeTo(1,1e-12));}}
    }
    expect(const PhotoEffectRecipe(mode:'gradientFill',gradientScale:0).valid,false);
    expect(const PhotoEffectRecipe(mode:'gradientFill',gradientShape:'invalid').valid,false);
    const legacy=PhotoEffectRecipe();expect(legacy.toJson().containsKey('gradientShape'),false);
  });
}
