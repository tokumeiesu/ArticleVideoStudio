import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/photocraft_live_gradient.dart';
import 'package:avs_next/photocraft_gradient_handles420.dart';
import 'package:avs_next/photocraft_gradient_stops.dart';

void main(){
  test('independent midpoint bias, legacy and recipe roundtrip',(){
    final ramp=PhotoGradientRamp(0,0xffffff,0,[[0,0,.25],[1,0xffffff]],[[0,1,.75],[1,0]]);
    expect(ramp.rgb(.25),0x808080);expect(ramp.opacity(.75),.5);
    expect(ramp.opacity(.25),closeTo(5/6,1e-10));
    expect(PhotoGradientRamp(0,0xffffff,1,[],[]).rgb(.25),0x404040);
    final recipe=PhotoEffectRecipe(mode:'gradientFill',gradientColorStops:ramp.colors,gradientOpacityStops:ramp.opacities);
    expect(recipe.valid,true);expect(PhotoEffectRecipe.fromJson(recipe.toJson()).gradientColorStops,ramp.colors);
    for(final invalid in [0.0,1.0,double.nan]){expect(photoGradientStopsValid([[0,0,invalid],[1,1]],opacity:false),false);}
  });
  test('angle marker position agrees with the sampler; seam delta and reverse',(){
    const root=PhotoEffectRecipe(mode:'gradientFill',gradientShape:'angle',styleAngle:30,gradientReverse:true);
    final guide=photoLiveHandles422(root,const Rect.fromLTWH(0,0,400,400));
    final inserted=photoGradientInsert425(root,false,.3);
    final marker=photoGradientStops422(inserted).firstWhere((s)=>!s.alpha&&s.index==1);
    expect(marker.location,closeTo(.3,1e-10));
    final p=photoAngleStopPoint427(marker,guide,1);
    expect(photoAngleTrack427(p,guide,1,row:1),closeTo(.3,1e-10));
    expect(photoAngleDelta427(photoAngleAnchor427(guide,.98,0),photoAngleAnchor427(guide,.02,0),guide),closeTo(.04,1e-10));
    final moved=photoGradientMoveStop422(inserted,marker,.1);
    expect(moved.gradientColorStops[1][0],closeTo(.6,1e-10));
    final a=30*math.pi/180;
    final sampler=PhotoGradientSampler(401,401,'angle',30,1,false,0,0);
    final x=(200+150*math.cos(-a+.3*2*math.pi)).round(),y=(200+150*math.sin(-a+.3*2*math.pi)).round();
    expect(sampler.at(x,y),closeTo(.3,.003));
  });
  testWidgets('midpoint control publishes only selected row', (tester) async {
    List<List<double>> colors=[[0,0],[1,0xffffff]],opacity=[[0,1],[1,0]];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:StatefulBuilder(builder:(context,refresh)=>PhotoGradientStopsEditor(ramp:PhotoGradientRamp(0,0xffffff,0,colors,opacity),enabled:true,onChanged:(c,a)=>refresh((){colors=c;opacity=a;})))))));
    final midpoint=find.byKey(const ValueKey('gradient-midpoint'));
    final box=tester.getRect(midpoint);
    await tester.tapAt(Offset(box.left+box.width*.25,box.center.dy));await tester.pump();
    expect(colors.first.length,3);expect(colors.first[2],lessThan(.4));expect(opacity,[[0,1],[1,0]]);
  });
}
