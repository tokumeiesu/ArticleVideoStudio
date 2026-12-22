import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_styles.dart';
import 'package:avs_next/photocraft_effect.dart';

void main(){
  test('chisel straight edge: planar ramp and reference offsets',(){
    const w=61,h=31,size=8.0;
    final a=Float32List(w*h);
    for(var y=0;y<h;y++){for(var x=15;x<46;x++){a[y*w+x]=1;}}
    final hard=photoBevelChiselHeight(a,w,h,size,'inner',false);
    final soft=photoBevelChiselHeight(a,w,h,size,'inner',true);
    for(var x=15;x<23;x++){
      expect(hard[15*w+x],closeTo((x-14)/9,1e-6));
      expect(soft[15*w+x],closeTo((x-13)/9,1e-6));
    }
    expect(hard[15*w+14],0);expect(hard[15*w+30],1);
    final outer=photoBevelChiselHeight(a,w,h,size,'outer',false);
    expect(outer[15*w+14],closeTo(1,1e-6));
    expect(outer[15*w+15],closeTo(10/9,1e-6));
    final emboss=photoBevelChiselHeight(a,w,h,size,'emboss',false);
    expect(emboss[15*w+14],closeTo(.5-.25/4.5,1e-6));
    expect(emboss[15*w+15],closeTo(.5+.25/4.5,1e-6));
    final eSoft=photoBevelChiselHeight(a,w,h,size,'emboss',true);
    expect(eSoft[15*w+10],greaterThan(emboss[15*w+10]));
    expect(photoBevelChiselHeight(Float32List(9),3,3,5,'outer',true),Float32List(9));
  });
  test('all chisel styles render, preserve original and roundtrip technique',(){
    const w=41,h=41;
    final raw=Uint8List(w*h*4),sel=Uint8List(w*h)..fillRange(0,w*h,255);
    for(var y=10;y<31;y++){for(var x=10;x<31;x++){final p=(y*w+x)*4;raw.setRange(p,p+4,[100,100,100,255]);}}
    final before=Uint8List.fromList(raw);
    for(final style in ['inner','outer','emboss','pillow']){
      for(final technique in ['chiselHard','chiselSoft']){
        final settings=PhotoBevelSettings(style:style,technique:technique);
        final r=PhotoEffectRecipe(mode:'bevel',bevel:settings);
        expect(r.valid,true);expect(PhotoEffectRecipe.fromJson(r.toJson()).bevel.technique,technique);
        final out=photoInnerBevelPixels(raw,w,h,sel,size:8,angle:180,strength:1,settings:settings);
        expect(out,isNot(before));expect(raw,before);
        expect(out[(20*w+20)*4],100);
        if(style=='inner'){for(var i=3;i<raw.length;i+=4){expect(out[i],raw[i]);}}
        else{expect(out[(20*w+9)*4+3],greaterThan(0));}
        expect(photoInnerBevelPixels(raw,w,h,sel,size:8,angle:180,strength:0,settings:settings),before);
      }
    }
    final legacy=const PhotoBevelSettings().toJson();
    expect(legacy.containsKey('technique'),false);
    expect(PhotoBevelSettings.fromJson(legacy).technique,'smooth');
    expect(const PhotoBevelSettings(technique:'bad').valid,false);
    expect(const PhotoBevelSettings().copyWith(technique:'chiselSoft').technique,'chiselSoft');
  });
}
