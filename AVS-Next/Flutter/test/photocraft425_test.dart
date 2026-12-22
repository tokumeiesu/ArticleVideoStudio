import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/photocraft_gradient_handles420.dart';

void main(){
  test('insert samples RGB channels, reverse, opacity and preserves effect stack',(){
    const fill=PhotoEffectRecipe(mode:'gradientFill',styleColor:0xff0000,gradientTo:0x0000ff,gradientReverse:true,gradientEndOpacity:0);
    const tone=PhotoEffectRecipe(mode:'tone',brightness:.1);
    const root=PhotoEffectRecipe(mode:'stack',stages:[fill,tone]);
    final added=photoGradientInsert425(root,false,.75);
    expect(added.valid,true);expect(added.stages.first.gradientColorStops,[[0,0xff0000],[.25,0xbf0040],[1,0x0000ff]]);
    expect(added.stages.first.gradientOpacityStops,isEmpty);
    expect(added.stages.last.toJson(),tone.toJson());
    final opacity=photoGradientInsert425(added,true,.75);
    expect(opacity.stages.first.gradientOpacityStops,[[0,1],[.25,.75],[1,0]]);
    expect(opacity.stages.first.gradientColorStops,added.stages.first.gradientColorStops);
    expect(photoGradientInsert425(opacity,true,.75),same(opacity));
    expect(photoGradientInsert425(opacity,true,double.nan),same(opacity));
    expect(root.stages.first.gradientColorStops,isEmpty);
  });
  test('edit and remove preserve minimum, reject stale markers and invalid values',(){
    const root=PhotoEffectRecipe(mode:'gradientFill',styleColor:0x000000,gradientTo:0xffffff);
    expect(photoGradientEdit425(root,photoGradientStops422(root).first,remove:true),same(root));
    final added=photoGradientInsert425(root,false,.5);
    final stop=photoGradientStops422(added).firstWhere((s)=>!s.alpha&&s.index==1);
    final changed=photoGradientEdit425(added,stop,value:1193046.0);
    expect(changed.gradientColorStops[1],[.5,0x123456]);
    expect(photoGradientEdit425(changed,stop,value:-1),same(changed));
    final removed=photoGradientEdit425(changed,stop,remove:true);
    expect(removed.gradientColorStops,[[0,0],[1,0xffffff]]);
    expect(photoGradientEdit425(removed,stop,remove:true),same(removed));
    const cyclic=PhotoEffectRecipe(mode:'gradientFill',gradientShape:'angle');
    expect(photoGradientInsert425(cyclic,false,.5).gradientColorStops,hasLength(3));
    var full=root;for(var i=1;i<=14;i++){full=photoGradientInsert425(full,false,i/15);}
    expect(full.gradientColorStops.length,16);
    expect(photoGradientInsert425(full,false,.01),same(full));
  });
  test('track projection matches displayed split stop markers',(){
    const guide=[Offset(20,30),Offset(240,150)];
    for(final alpha in [false,true]){
      final marker=PhotoGradientStop422(1,alpha,.37,Colors.white);
      final p=photoGradientStopPoint422(marker,guide,2);
      expect(photoGradientTrack425(p,guide,2,row:alpha?-1:1),closeTo(.37,1e-10));
      expect(photoGradientTrack425(p,guide,2),isNull);
    }
    expect(photoGradientTrack425(const Offset(500,500),guide,2),isNull);
    expect(photoGradientTrack425(Offset.zero,[Offset.zero,Offset.zero],1),isNull);
  });
}
