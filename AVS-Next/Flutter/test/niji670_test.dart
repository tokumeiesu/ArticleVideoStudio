import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/puppet_viewport670.dart';

void main(){
  test('zoom and position resets are independent and bounded',(){
    final c=TransformationController();
    final m=Matrix4.identity();m.setEntry(0,3,32);m.setEntry(1,3,-64);c.value=m;
    NijiViewportControls670.setZoom(c,3);
    expect(c.value.getMaxScaleOnAxis(),closeTo(3,1e-9));
    expect(c.value.entry(0,3),32);expect(c.value.entry(1,3),-64);
    NijiViewportControls670.resetPosition(c);
    expect(c.value.getMaxScaleOnAxis(),closeTo(3,1e-9));
    expect(c.value.entry(0,3),0);expect(c.value.entry(1,3),0);
    NijiViewportControls670.setZoom(c,100);expect(c.value.getMaxScaleOnAxis(),closeTo(8,1e-9));
    NijiViewportControls670.setZoom(c,-1);expect(c.value.getMaxScaleOnAxis(),closeTo(.2,1e-9));
    NijiViewportControls670.setZoom(c,double.nan);expect(c.value.getMaxScaleOnAxis(),closeTo(.2,1e-9));c.dispose();
  });
  testWidgets('footer follows shared viewport and disables independent mode',(tester)async{
    final c=TransformationController();
    Future<void> show(bool enabled)async{
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[NijiViewportControls670(controller:c,enabled:enabled,children:const [])]))));
      await tester.pump();
    }
    await show(true);expect(find.text('100%'),findsOneWidget);
    NijiViewportControls670.setZoom(c,2);await tester.pump();expect(find.text('200%'),findsOneWidget);
    await tester.tap(find.byTooltip('倍率をリセット'));await tester.pump();expect(find.text('100%'),findsOneWidget);
    await show(false);expect(tester.widget<Slider>(find.byKey(const ValueKey('niji-zoom'))).onChanged,isNull);
    expect(tester.widget<IconButton>(find.byWidgetPredicate((w)=>w is IconButton && w.tooltip=='位置をリセット')).onPressed,isNull);
    await tester.pumpWidget(const SizedBox.shrink());c.dispose();
  });
  testWidgets('side rail scrolls and does not replace existing actions',(tester)async{
    var calls=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SizedBox(height:90,child:NijiViewportRail670(children:[for(var i=0;i<8;i++)IconButton(tooltip:'Tool $i',onPressed:()=>calls++,icon:const Icon(Icons.edit))])))));
    await tester.tap(find.byTooltip('Tool 0'));expect(calls,1);expect(tester.takeException(),isNull);
  });
}
