import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/photocraft_effect.dart';
import 'package:avs_next/photocraft_gradient_handles420.dart';

void main(){
  const bounds=Rect.fromLTWH(120,0,720,540);
  for(final shape in ['linear','radial','angle','reflected','diamond']){
    test('$shape geometry round trips and preserves the effect stack',(){
      final stage=PhotoEffectRecipe(mode:'gradientFill',gradientShape:shape,styleAngle:35,gradientScale:.8,gradientX:.1,gradientY:-.2,gradientColorStops:const [[0,0],[.5,0xff0000],[1,0xffffff]],gradientOpacityStops:const [[0,1],[1,.5]]);
      const mask=PhotoEffectRecipe(mode:'mask',maskDabs:[[.5,.5,.03,.75,0]]);
      final root=PhotoEffectRecipe(mode:'stack',stages:[stage,mask]);
      final h=photoLiveHandles422(stage,bounds),center=bounds.center+const Offset(72,-108);
      expect(((shape=='linear'?(h[0]+h[1])/2:h[0])-center).distance,lessThan(1e-8));
      final round=photoGradientLine422(root,bounds,h[0],h[1]);
      expect(round.valid,true);expect(round.stages[0].styleAngle,closeTo(35,1e-10));
      expect(round.stages[0].gradientScale,closeTo(.8,1e-10));
      expect(round.stages[0].gradientX,closeTo(.1,1e-10));
      expect(round.stages[0].gradientY,closeTo(-.2,1e-10));
      expect(round.stages[0].gradientColorStops,stage.gradientColorStops);
      expect(round.stages[0].gradientOpacityStops,stage.gradientOpacityStops);
      expect(round.stages[1].toJson(),mask.toJson());
      const delta=Offset(36,54);
      final moved=photoGradientLine422(root,bounds,h[0]+delta,h[1]+delta).stages[0];
      expect(moved.gradientX,closeTo(.15,1e-10));expect(moved.gradientY,closeTo(-.1,1e-10));
      final resized=photoGradientLine422(root,bounds,h[0],h[0]+(h[1]-h[0])*1.2).stages[0];
      expect(resized.gradientScale,closeTo(.96,1e-10));
      if(shape!='linear'){expect(resized.gradientX,closeTo(.1,1e-10));expect(resized.gradientY,closeTo(-.2,1e-10));}
      expect(photoGradientLine422(root,bounds,h[0],h[0]),same(root));
      expect(photoGradientOutline422(shape,h)==null,shape=='linear');
    });
  }
  test('split stop movement preserves values, ordering, other row and stage',(){
    const fill=PhotoEffectRecipe(mode:'gradientFill',gradientShape:'radial',gradientReverse:true,gradientColorStops:[[0,0],[.3,0x123456],[1,0xffffff]],gradientOpacityStops:[[0,1],[.7,.2],[1,.5]]);
    const tone=PhotoEffectRecipe(mode:'tone',brightness:.1);
    const root=PhotoEffectRecipe(mode:'stack',stages:[fill,tone]);
    final markers=photoGradientStops422(fill),color=markers.firstWhere((s)=>!s.alpha&&s.index==1),alpha=markers.firstWhere((s)=>s.alpha&&s.index==1);
    expect(color.location,closeTo(.7,1e-10));
    final moved=photoGradientMoveStop422(root,color,.2);
    expect(moved.valid,true);expect(moved.stages[0].gradientColorStops[1][0],closeTo(.1,1e-10));
    expect(moved.stages[0].gradientColorStops[1][1],0x123456);
    expect(moved.stages[0].gradientOpacityStops,fill.gradientOpacityStops);
    expect(moved.stages[1].toJson(),tone.toJson());
    final clipped=photoGradientMoveStop422(root,color,100).stages[0];
    expect(clipped.gradientColorStops[1][0],greaterThan(0));
    final op=photoGradientMoveStop422(root,alpha,-.1).stages[0];
    expect(op.gradientOpacityStops[1][0],closeTo(.8,1e-10));expect(op.gradientColorStops,fill.gradientColorStops);
    expect(root.stages[0].gradientColorStops[1][0],.3);
    expect(photoGradientMoveStop422(root,color,0),same(root));
    expect(photoGradientStops422(const PhotoEffectRecipe(mode:'gradientFill',gradientShape:'angle')),hasLength(4));
  });
  test('legacy two-stop ramp materializes just the changed row',(){
    const fill=PhotoEffectRecipe(mode:'gradientFill',styleColor:0x224466,gradientTo:0xffffff);
    final marker=photoGradientStops422(fill).first;
    final moved=photoGradientMoveStop422(fill,marker,.2);
    expect(moved.valid,true);expect(moved.gradientColorStops,[[.2,2245734.0],[1,16777215.0]]);
    expect(moved.gradientOpacityStops,isEmpty);expect(fill.gradientColorStops,isEmpty);
  });
}
