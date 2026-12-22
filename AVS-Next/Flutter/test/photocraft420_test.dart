import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/photocraft_gradient_handles420.dart';

void main(){
  test('linear handles round trip and preserve the entire effect stack',(){
    const rect=Rect.fromLTWH(120,0,720,540);
    const stage=PhotoEffectRecipe(mode:'gradientFill',styleAngle:35,gradientScale:.8,gradientX:.1,gradientY:-.2,gradientColorStops:[[0,0],[.5,0xff0000],[1,0xffffff]],gradientOpacityStops:[[0,1],[1,.5]]);
    const mask=PhotoEffectRecipe(mode:'mask',maskDabs:[[.5,.5,.03,.75,0]]);
    const root=PhotoEffectRecipe(mode:'stack',stages:[stage,mask]);
    final h=photoGradientHandles420(stage,rect);
    final round=photoGradientLine420(root,rect,h[0],h[1]);
    expect(round.valid,true);expect(round.stages[0].gradientScale,closeTo(.8,1e-10));
    expect(round.stages[0].styleAngle,closeTo(35,1e-10));
    expect(round.stages[0].gradientColorStops,stage.gradientColorStops);
    expect(round.stages[0].gradientOpacityStops,stage.gradientOpacityStops);
    expect(round.stages[1].toJson(),mask.toJson());
    const shift=Offset(36,54);
    final move=photoGradientLine420(root,rect,h[0]+shift,h[1]+shift);
    expect(move.stages[0].gradientX,closeTo(.15,1e-10));
    expect(move.stages[0].gradientY,closeTo(-.1,1e-10));
    final rotated=photoGradientLine420(root,rect,rect.center-const Offset(0,100),rect.center+const Offset(0,100));
    expect(rotated.stages[0].styleAngle,closeTo(270,1e-10));
    expect(rotated.valid,true);expect(root.stages[0].gradientX,.1);
    expect(photoLinearGradient420(const PhotoEffectRecipe(mode:'gradientFill',gradientShape:'radial')),isNull);
    expect(photoGradientLine420(root,rect,h[0],h[0]),same(root));
  });
  test('normal image mask preview recipe and final recipe use same alpha processing',(){
    const w=80,h=60;
    final source=Uint8List(w*h*4);
    for(var i=0;i<source.length;i+=4){source.setRange(i,i+4,[100,150,200,210]);}
    final original=Uint8List.fromList(source);
    const root=PhotoEffectRecipe(mode:'stack',stages:[PhotoEffectRecipe(mode:'tone',brightness:.1),PhotoEffectRecipe(mode:'mask',maskDabs:[[.5,.5,.04,1,0]])]);
    final dabs=<List<double>>[[.25,.25,.04,1,0],[.5,.5,.04,.5,1]];
    final draft=photoMaskWithDabs(root,dabs),commit=photoMaskWithDabs(root,dabs);
    expect(draft.toJson(),commit.toJson());
    final before=photoEffectPixels(source,w,h,root),after=photoEffectPixels(source,w,h,commit);
    expect(photoEffectPixels(source,w,h,draft),after);
    expect(after,isNot(equals(before)));expect(source,original);
    expect(root.stages[1].maskDabs.length,1);
  });
}
