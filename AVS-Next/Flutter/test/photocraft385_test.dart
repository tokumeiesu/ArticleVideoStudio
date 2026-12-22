import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
void main(){
  test('polygon uses source-normalized even-odd coverage',(){
    const r=PhotoEffectRecipe(shape:'lasso',points:[[.25,.25],[.75,.25],[.75,.75],[.25,.75]]);
    final mask=photoEffectCoverage(4,4,r);
    expect(mask,[0,0,0,0,0,255,255,0,0,255,255,0,0,0,0,0]);
    expect(photoEffectRecipeRoundTrip(r),r.toJson());
  });
  test('feather and invert preserve complementary masks',(){
    const a=PhotoEffectRecipe(shape:'rect',points:[[.2,.2],[.8,.8]],feather:.1);
    const b=PhotoEffectRecipe(shape:'rect',points:[[.2,.2],[.8,.8]],feather:.1,invert:true);
    final x=photoEffectCoverage(20,20,a),y=photoEffectCoverage(20,20,b);
    expect(x.any((v)=>v>0&&v<255),true);for(var i=0;i<x.length;i++){expect(x[i]+y[i],255);}
  });
  test('mask multiplies alpha, RGB is unchanged; tone preserves alpha and original',(){
    final raw=Uint8List.fromList([10,20,30,128,50,60,70,200]);
    const mask=PhotoEffectRecipe(shape:'rect',points:[[0,0],[.5,1]],mode:'mask',strength:.5);
    expect(photoEffectPixels(raw,2,1,mask),[10,20,30,128,50,60,70,100]);
    const tone=PhotoEffectRecipe(shape:'rect',points:[[0,0],[.5,1]],brightness:.2);
    expect(photoEffectPixels(raw,2,1,tone),[61,71,81,128,50,60,70,200]);
    expect(raw,[10,20,30,128,50,60,70,200]);
  });
  test('invalid recipe cannot be rasterized',(){expect(()=>photoEffectCoverage(2,2,const PhotoEffectRecipe(shape:'lasso',points:[[0,0],[1,1]])),throwsFormatException);});
}
Map<String,dynamic> photoEffectRecipeRoundTrip(PhotoEffectRecipe r)=>PhotoEffectRecipe.fromJson(r.toJson()).toJson();
