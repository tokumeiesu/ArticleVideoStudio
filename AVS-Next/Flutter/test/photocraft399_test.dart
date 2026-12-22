import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/photocraft_live_gradient.dart';
import 'package:avs_next/photocraft_gradient_stops.dart';
void main(){
  test('independent color and opacity positions, legacy fallback, and JSON',(){
    const r=PhotoEffectRecipe(mode:'gradientFill',styleAngle:0,gradientColorStops:[[0,0],[.5,0xff0000],[1,0xffffff]],gradientOpacityStops:[[0,1],[.25,0],[1,1]]);
    expect(r.valid,true);expect(PhotoEffectRecipe.fromJson(r.toJson()).toJson(),r.toJson());
    final ramp=PhotoGradientRamp(0,0xffffff,1,r.gradientColorStops,r.gradientOpacityStops);
    expect(ramp.rgb(.5),0xff0000);expect(ramp.opacity(.25),0);expect(ramp.opacity(.5),closeTo(1/3,1e-12));
    final p=photoEffectPixels(Uint8List(16),4,1,r);
    expect(p.sublist(0,4),[0,0,0,255]);expect(p.sublist(4,8),[0,0,0,0]);expect(p.sublist(8,12),[255,0,0,85]);expect(p.sublist(12,16),[255,128,128,170]);
    final legacy=PhotoGradientRamp(0,0xffffff,.2,[],[]);expect(legacy.rgb(.5),0x808080);expect(legacy.opacity(.5),closeTo(.6,1e-12));
    expect(const PhotoEffectRecipe(mode:'gradientFill',gradientColorStops:[[0,0],[0,1]]).valid,false);
    expect(const PhotoEffectRecipe(mode:'gradientFill',gradientColorStops:[[0,0],[1,1.5]]).valid,false);
    expect(const PhotoEffectRecipe(mode:'gradientFill',gradientOpacityStops:[[0,0],[1,1.1]]).valid,false);
    expect(const PhotoEffectRecipe(mode:'tone',gradientOpacityStops:[[0,0],[1,1]]).valid,false);
    final bounded=PhotoGradientRamp(0,0,1,[[.2,0xff0000],[.8,0x0000ff]],[[.3,.4],[.7,.8]]);
    expect(bounded.rgb(0),0xff0000);expect(bounded.rgb(1),0x0000ff);expect(bounded.opacity(0),.4);expect(bounded.opacity(1),.8);
  });
  test('multi-stop overlay preserves original alpha and selection',(){
    final raw=Uint8List.fromList([10,20,30,128,0,0,0,0,10,20,30,255,10,20,30,128]);
    const r=PhotoEffectRecipe(mode:'gradientOverlay',styleAngle:0,gradientColorStops:[[0,0xff0000],[.5,0xff0000],[1,0x00ff00]],shape:'rect',points:[[0,0],[.75,1]]);
    final p=photoEffectPixels(raw,4,1,r);expect(p.sublist(0,4),[255,0,0,128]);expect(p.sublist(4,8),raw.sublist(4,8));expect(p.sublist(12,16),raw.sublist(12,16));
  });
  testWidgets('split rows insert independently and remove selected stop',(tester)async{
    List<List<double>> colors=[],opacities=[];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:320,child:StatefulBuilder(builder:(context,setState)=>PhotoGradientStopsEditor(ramp:PhotoGradientRamp(0,0xffffff,1,colors,opacities),enabled:true,onChanged:(c,a)=>setState((){colors=c;opacities=a;}))))))));
    await tester.tap(find.byKey(const ValueKey('color-track')));await tester.pump();expect(colors.length,3);expect(opacities.length,2);
    await tester.tap(find.byKey(const ValueKey('opacity-track')));await tester.pump();expect(colors.length,3);expect(opacities.length,3);
    await tester.tap(find.byTooltip('ストップを削除'));await tester.pump();expect(opacities.length,2);expect(colors.length,3);
  });
}
