import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/image_canvas.dart';

void main(){
  const black=[[.55,.55,.05,1.0,0.0]],white=[[.55,.55,.05,1.0,1.0]];
  test('mask brush retains ordered other effects, and white restores original alpha',(){
    const tone=PhotoEffectRecipe(mode:'tone',brightness:.1);
    const base=PhotoEffectRecipe(mode:'stack',stages:[tone]);
    final painted=photoMaskWithDabs(base,black);
    expect(painted.stages.map((r)=>r.mode),['tone','mask']);
    expect(base.stages.length,1);
    final again=photoMaskWithDabs(painted,white);
    expect(again.stages.length,2);expect(again.stages.first.toJson(),tone.toJson());
    final pixels=Uint8List.fromList(List.generate(100,(_)=>[10,20,30,128]).expand((v)=>v).toList());
    expect(photoEffectPixels(pixels,10,10,painted)[(5*10+5)*4+3],0);
    expect(photoEffectPixels(pixels,10,10,again),photoEffectPixels(pixels,10,10,tone));
    expect(photoChangeFirstMask(painted,remove:true)!.stages.single.toJson(),tone.toJson());
    final hidden=photoChangeFirstMask(painted,remove:false)!;
    expect(photoFirstMask(hidden)!.strength,0);
    expect(photoChangeFirstMask(hidden,remove:false)!.toJson(),painted.toJson());
    expect(photoChangeFirstMask(photoMaskWithDabs(null,black),remove:true),isNull);
  });
  test('reject rather than truncate full mask or effect list',(){
    final full=PhotoEffectRecipe(mode:'mask',maskDabs:List.generate(2048,(_)=>black.single));
    expect(()=>photoMaskWithDabs(full,black),throwsStateError);
    final stages=PhotoEffectRecipe(mode:'stack',stages:List.filled(8,const PhotoEffectRecipe()));
    expect(()=>photoMaskWithDabs(stages,black),throwsStateError);
    expect(()=>photoMaskWithDabs(null,[[.5,.5,.1,1,0]]),throwsStateError);
  });
  test('mask target excludes play-view brush tool, pixel target restores it',(){
    final c=RasterControls();c.targetMask('layer');expect(c.currentTool,'maskBrush');expect(c.brushTool,false);
    c.tool('pen');expect(c.currentTool,'maskBrush');c.targetPixels();expect(c.brushTool,true);expect(c.maskTarget,isNull);c.dispose();
  });
  test('inner shadow changes edge color, preserves alpha and transparent pixels',(){
    final raw=Uint8List(9*9*4);for(var y=2;y<7;y++){for(var x=2;x<7;x++){final i=(y*9+x)*4;raw[i]=255;raw[i+3]=128;}}
    const r=PhotoEffectRecipe(mode:'innerShadow',styleSize:2,styleDistance:2,styleAngle:180);
    final out=photoEffectPixels(raw,9,9,r);expect(r.valid,true);
    expect(out[(4*9+2)*4],lessThan(255));
    for(var i=3;i<out.length;i+=4){expect(out[i],raw[i]);}
    expect(out.sublist(0,4),raw.sublist(0,4));
  });
}
