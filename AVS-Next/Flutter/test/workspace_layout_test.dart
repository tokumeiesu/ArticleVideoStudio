import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workspace_layout.dart';
void main(){
  test('catalog reveal uses the same adaptive grid row geometry',(){
    final names=['A','B','C','D','E'];final heights={'A':500.0,'D':600.0};
    expect(workspaceDockRowOffset(names,'E',2,700,420,heights),1100.0);
    expect(workspaceDockRowOffset(names,'C',2,350,420,heights),920.0);
    expect(workspaceDockRowOffset(names,'missing',2,700,420,heights),isNull);
  });
  test('pair resize keeps total weight and valid range',(){
    expect(resizeDockPair(1,3,1),(2.0,2.0));
    expect(resizeDockPair(1,3,-99),(.25,3.75));
    expect(resizeDockPair(3,3,99),(4.0,2.0));
  });
  testWidgets('drag boundary updates both weights and preserves width',(tester)async{
    final weights={'A':1.0,'B':3.0};
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:700,height:550,child:StatefulBuilder(builder:(context,setState)=>WorkspaceLayout(names:const ['A','B'],columns:2,height:360,heights:const {},widths:weights,onDockWidth:(_,__) {},onDockWidths:(pair)=>setState(()=>weights.addAll(pair)),onDockHeight:(_,__) {},onResetHeights:(){},onColumns:(_){},onHeight:(_){},onReorder:(_,__) {},buildDock:(_)=>const SizedBox.shrink())))))));
    final grip=find.byKey(const ValueKey('boundary-A-B'));
    expect(grip,findsOneWidget);
    final drag=await tester.startGesture(tester.getCenter(grip));
    await drag.moveBy(const Offset(20,0));await tester.pump();
    await drag.moveBy(const Offset(40,0));await tester.pump();await drag.up();await tester.pump();
    expect(weights['A'],greaterThan(1));expect(weights['A']!+weights['B']!,closeTo(4,1e-9));
    expect(tester.getSize(find.byKey(const ValueKey('A'))).width+tester.getSize(find.byKey(const ValueKey('B'))).width,closeTo(700,1e-6));
  });
  testWidgets('relative widths fit the row and single column uses full width',(tester)async{
    Widget layout(int columns)=>MaterialApp(home:Scaffold(body:Center(child:SizedBox(width:700,height:550,child:WorkspaceLayout(names:const ['A','B'],columns:columns,height:360,heights:const {},widths:const {'A':1.0,'B':3.0},onDockWidth:(_,__) {},onDockHeight:(_,__) {},onResetHeights:(){},onColumns:(_){},onHeight:(_){},onReorder:(_,__) {},buildDock:(_)=>const SizedBox.shrink())))));
    await tester.pumpWidget(layout(2));
    expect(tester.getSize(find.byKey(const ValueKey('A'))).width,closeTo(295,0.01));
    expect(tester.getSize(find.byKey(const ValueKey('B'))).width,closeTo(405,0.01));
    await tester.pumpWidget(layout(1));
    expect(tester.getSize(find.byKey(const ValueKey('A'))).width,closeTo(700,0.01));
  });
  testWidgets('bottom edge resizes without a dedicated control row',(tester)async{
    final heights=<String,double>{};
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(context,setState)=>WorkspaceLayout(
      names:const ['A'],columns:1,height:420,heights:heights,widths:const {},onDockWidth:(_,__) {},onDockHeight:(n,v)=>setState(()=>heights[n]=v),
      onResetHeights:(){},onColumns:(_){},onHeight:(_){},onReorder:(_,__) {},buildDock:(_)=>const SizedBox.shrink())))));
    final edge=find.byKey(const ValueKey('size-A'));
    await tester.drag(edge,const Offset(0,50));await tester.pump();
    expect(heights['A'],greaterThan(420));expect(find.text('標準高さ'),findsNothing);expect(tester.takeException(),isNull);
  });
}
