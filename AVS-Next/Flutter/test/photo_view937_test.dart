import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/image_canvas.dart';
import '../lib/photo_view937.dart';
void main(){
  test('focal zoom leaves the same image coordinate under the pointer',(){
    const center=Offset(.51,.53),p=Offset(.62,.37),half=Offset(.5,.5);
    final z=photoZoomAnchor937(center,2,3,p);
    expect((center+(p-half)/2-z-(p-half)/3).distance,lessThan(1e-12));
    expect(photoViewClamp937(1,z),half);
    expect(photoZoomClip937(.001),.25);
  });
  testWidgets('plain wheel and trackpad zoom normal canvas, not an edit mode',(tester)async{
    final c=RasterControls();
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:ImageCanvasEditor(basePath:null,layers:const [],controls:c,layerId:null,enabled:true,onSave:(_)async{}))));
    final f=find.byKey(const ValueKey('photo-view-navigation937'));
    final rect=tester.getRect(f),p=Offset(rect.left+rect.width*.69,rect.top+rect.height*.33);
    tester.binding.handlePointerEvent(PointerScrollEvent(position:p,kind:PointerDeviceKind.mouse,scrollDelta:const Offset(0,-120),viewId:tester.view.viewId));await tester.pump();
    expect(c.zoom,greaterThan(1));expect(c.center.dx,greaterThan(.5));expect(c.center.dy,lessThan(.5));
    tester.binding.handlePointerEvent(PointerScrollEvent(position:p,kind:PointerDeviceKind.mouse,scrollDelta:const Offset(0,120),viewId:tester.view.viewId));await tester.pump();
    expect(c.zoom,closeTo(1,1e-8));
    tester.binding.handlePointerEvent(PointerScrollEvent(position:p,kind:PointerDeviceKind.mouse,scrollDelta:const Offset(0,120),viewId:tester.view.viewId));await tester.pump();
    expect(c.zoom,lessThan(1));
    tester.binding.handlePointerEvent(PointerPanZoomStartEvent(pointer:9,position:p,viewId:tester.view.viewId));await tester.pump();
    tester.binding.handlePointerEvent(PointerPanZoomUpdateEvent(pointer:9,position:p,scale:2,viewId:tester.view.viewId));await tester.pump();
    expect(c.zoom,greaterThan(1));expect(c.hasDraft,false);
    tester.binding.handlePointerEvent(PointerPanZoomEndEvent(pointer:9,position:p,viewId:tester.view.viewId));
    await tester.pumpWidget(const SizedBox.shrink());c.dispose();
  });
  for(final dark in [false,true])testWidgets('zoom controls are usable in a narrow bright/dark viewport '+dark.toString(),(tester)async{
    var change=0.0;
    await tester.pumpWidget(MaterialApp(theme:dark?ThemeData.dark():ThemeData.light(),home:Scaffold(body:Align(alignment:Alignment.topLeft,child:SizedBox(width:150,child:PhotoZoomBar937(zoom:2,change:(z)=>change=z))))));
    expect(tester.takeException(),isNull);expect(find.text('200%'),findsOneWidget);
    await tester.tap(find.byTooltip('縮小'));expect(change,1.6);
    await tester.tap(find.byTooltip('全体に合わせる'));expect(change,1);
  });
}
