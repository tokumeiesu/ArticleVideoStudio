import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/timeline_dock_controls.dart';
void main(){
 test('pinned ruler is on the same tick axis as clip rows',(){
  expect(rulerTick(50,200,1000,4000,12000),2000);
  expect(rulerTick(-10,200,1000,4000,12000),1000);
  expect(rulerTick(250,200,1000,4000,12000),5000);
  expect(rulerMarks(1000,4000,1000,300),[2000,4000]);
  expect(rulerLabel(1250,1000),'1.25s');
 });
 test('layer removal retains folder trees and locked material',(){
  final lane=<String,dynamic>{'id':'a','locked':false};final lanes=[lane,<String,dynamic>{'id':'b'}];
  expect(canRemoveTimelineLane(lane,lanes,[{'lane':'a','asset':'image'}]),true);
  expect(canRemoveTimelineLane(lane,lanes,[{'lane':'a','asset':null}]),false);
  expect(canRemoveTimelineLane(lane,lanes,[{'lane':'a','asset':'image','parent':'folder'}]),false);
  expect(canRemoveTimelineLane(lane,lanes,[{'lane':'a','asset':'image','locked':true}]),false);
  expect(canRemoveTimelineLane(lane,[lane],[]),false);
 });
 testWidgets('tap scrubs by the ruler rather than full timeline length',(tester)async{
  int? tick;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:TimelineRuler(origin:1000,span:4000,total:12000,rate:1000,tick:1000,onSeek:(v)=>tick=v))));
  final rect=tester.getRect(find.byType(TimelineRuler));
  await tester.tapAt(Offset(rect.left+timelineHeaderWidth+(rect.width-timelineHeaderWidth)/2,rect.top+14));
  expect(tick,3000);
 });
}
