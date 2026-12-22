import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:avs_next/workspace_layout.dart';
import 'package:avs_next/timeline_gesture.dart';
void main(){
  testWidgets('individual dock height keeps dock identity', (tester) async {
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:WorkspaceLayout(names:const ['A','B'],columns:2,height:420,heights:const {'A':500},widths:const {},onDockWidth:(_,__) {},onDockHeight:(_,__) {},onResetHeights:(){},onColumns:(_){},onHeight:(_){},onReorder:(_,__) {},buildDock:(name)=>Text('dock-$name')))));
    expect(tester.getSize(find.byKey(const ValueKey('A'))).height,500);
    expect(tester.getSize(find.byKey(const ValueKey('B'))).height,420);
  });
  test('drag retains ids, fixed scale, revision and single commit command',(){
    final g=TimelineGesture(id:'a',ids:['a','b'],revision:9,start:1000,duration:5000,ticksPerPixel:10,trim:false);
    g.pixels=12.5;expect(g.command,{'op':'move','ids':['a','b'],'delta':125,'expected_revision':9});
    final t=TimelineGesture(id:'a',ids:['a'],revision:9,start:1000,duration:5000,ticksPerPixel:10,trim:true);
    t.pixels=20;expect(t.changed,false);t.pixels=-1000;expect(t.trimmedDuration,1);
  });
  test('diagonal drag retains lane offsets and clamps lane bounds',(){
    final g=TimelineGesture(id:'a',ids:['a','b'],revision:9,start:1000,duration:5000,ticksPerPixel:10,trim:false,minLaneDelta:-1,maxLaneDelta:2);
    g.pixels=12.5;g.verticalPixels=50;expect(g.command,{'op':'move','ids':['a','b'],'delta':125,'lane_delta':1,'expected_revision':9});
    g.pixels=0;g.verticalPixels=500;expect(g.changed,true);expect(g.laneDelta,2);g.verticalPixels=-500;expect(g.laneDelta,-1);
  });
  test('left trim preserves end and cannot extend',(){
    final g=TimelineGesture(id:'a',ids:['a'],revision:2,start:1000,duration:5000,ticksPerPixel:10,trim:true,leftTrim:true);
    g.pixels=20;expect(g.trimmedStart,1200);expect(g.trimmedDuration,4800);expect(g.command['start'],1200);
    g.pixels=-100;expect(g.changed,false);g.pixels=1000;expect(g.trimmedStart,5999);expect(g.trimmedDuration,1);
  });
  test('folder resize extends either edge without negative start',(){
    final r=TimelineGesture(id:'folder',ids:['folder'],revision:2,start:100,duration:200,ticksPerPixel:1,trim:true,allowExtend:true)..pixels=100;
    expect(r.trimmedDuration,300);expect(r.trimmedStart,100);
    final l=TimelineGesture(id:'folder',ids:['folder'],revision:2,start:100,duration:200,ticksPerPixel:1,trim:true,leftTrim:true,allowExtend:true)..pixels=-500;
    expect(l.trimmedStart,0);expect(l.trimmedDuration,300);
  });
  test('command envelope and Japanese UTF-8',(){
    final command={'op':'add_folder','name':'イラスト','parent':null,'lane':'lane-1','start':0,'duration':5000};
    expect(jsonDecode(utf8.decode(utf8.encode(jsonEncode(command)))),command);
  });
}
