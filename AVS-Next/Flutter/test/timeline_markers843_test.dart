import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/timeline_markers843.dart';
import 'package:avs_next/timeline_dock_controls.dart';

void main(){
 const a=TimelineMarker843('marker-2','Scene start',1000),b=TimelineMarker843('marker-3','Camera cut',5000);
 const rows=[a,b];
 test('marker visibility is profile-level and never part of the project data',(){
  final project={'legacy':{'timeline_markers843':[
    {'id':a.id,'name':a.name,'tick':a.tick},{'id':b.id,'name':b.name,'tick':b.tick}]}};
  for(final workspace in ['Editing','3D Modeling','DAW']){
    expect(readMarkerVisibility843({'preset':workspace,markerVisibilityKey843:true}),isTrue);
    expect(readMarkerVisibility843({'preset':workspace}),isFalse);
    expect(readTimelineMarkers843(project).map((r)=>r.id),[a.id,b.id]);
  }
  expect(adjacentMarker843(rows,1000,true)?.id,b.id);expect(adjacentMarker843(rows,5000,false)?.id,a.id);
  expect(adjacentMarker843(rows,5000,true),isNull);
 });
 testWidgets('optional marker row uses the same timeline ruler and playhead in both workspaces',(t) async {
   var tick=0,adds=0,rev=4,visible=true;
   String workspace='編集';TimelineMarker843? selected;
   final moves=<(String,int,int)>[],actions=<String>[];
   late StateSetter update;
   await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(context,setState){
      update=setState;
      void seek(int at)=>setState(()=>tick=at);
      return Scaffold(body:Column(children:[
        Text(workspace),
        TimelineMarkerKeyScope843(visible:visible,canChange:true,onAdd:()=>adds++,child:Column(children:[
         TimelineRuler(origin:0,span:10000,total:10000,rate:1000,tick:tick,onSeek:seek),
         if(visible)TimelineMarkerStrip843(markers:rows,selected:selected?.id,origin:0,span:10000,total:10000,
           tick:tick,rate:1000,revision:rev,writable:true,onSelect:(v)=>setState(()=>selected=v),
           onSeek:seek,onAction:(a,v)=>actions.add('$a:${v?.id}'),onMove:(m,at,r)=>moves.add((m.id,at,r))),
        ])),
      ]));
   })));
   await t.pumpAndSettle();
   await t.tap(find.byType(TimelineRuler));await t.pumpAndSettle();await t.sendKeyEvent(LogicalKeyboardKey.keyM);expect(adds,1);
   await t.tap(find.byKey(ValueKey(a.id)));await t.pump(const Duration(milliseconds:350));await t.pumpAndSettle();expect(tick,1000);
   await t.sendKeyEvent(LogicalKeyboardKey.f2);expect(actions.last,'rename:${a.id}');
   await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);await t.sendKeyEvent(LogicalKeyboardKey.keyD);await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
   expect(actions.last,'duplicate:${a.id}');
   await t.sendKeyEvent(LogicalKeyboardKey.delete);expect(actions.last,'delete:${a.id}');
   await t.tap(find.byTooltip('次のマーカー'));await t.pumpAndSettle();expect(tick,5000);
   expect(t.widget<TimelineRuler>(find.byType(TimelineRuler)).tick,5000);
   await t.drag(find.byKey(ValueKey(b.id)),const Offset(50,0));await t.pumpAndSettle();
   expect(moves.single.$1,b.id);expect(moves.single.$2,greaterThan(5000));expect(moves.single.$3,4);
   final drag=await t.startGesture(t.getCenter(find.byKey(ValueKey(b.id))));
   await drag.moveBy(const Offset(60,0));await t.pump();update(()=>rev++);await t.pump();await drag.up();
   expect(moves.length,1);
   update((){workspace='3Dモデリング';visible=false;});await t.pumpAndSettle();
   expect(find.byKey(ValueKey(b.id)),findsNothing);
   await t.tap(find.byType(TimelineRuler));await t.pumpAndSettle();await t.sendKeyEvent(LogicalKeyboardKey.keyM);expect(adds,1);
   update(()=>visible=true);await t.pumpAndSettle();
   expect(find.byKey(ValueKey(b.id)),findsOneWidget);expect(find.text('3Dモデリング'),findsOneWidget);
   await t.tap(find.byKey(ValueKey(a.id)));await t.pump(const Duration(milliseconds:350));await t.pumpAndSettle();expect(t.widget<TimelineRuler>(find.byType(TimelineRuler)).tick,a.tick);
 });

 testWidgets('short dock can scroll optional ruler bands without an overflow',(t)async{
   await t.pumpWidget(const MaterialApp(home:Scaffold(body:Align(alignment:Alignment.topLeft,child:SizedBox(height:75,child:Column(children:[
    TimelineHeaderBands843(available:75,children:[SizedBox(height:90,child:Text('tempo')),SizedBox(height:30,child:Text('markers'))]),
    Expanded(child:Text('clip')),
   ]))))));
   expect(t.takeException(),isNull);
   await t.drag(find.byType(SingleChildScrollView),const Offset(0,-100));await t.pumpAndSettle();
   expect(t.getRect(find.text('markers')).top,lessThan(75));
   expect(find.text('clip'),findsOneWidget);
 });
}
