import 'package:flutter_test/flutter_test.dart';
import '../lib/timeline_folder_rows.dart';
import '../lib/timeline_gesture.dart';
void main(){
  test('left clip preserves original signed source timing',(){
    final root=<String,dynamic>{'id':'root','parent':null,'start':0,'duration':400};
    final child=<String,dynamic>{'id':'child','parent':'root','start':-100,'duration':800};
    final leaf=<String,dynamic>{'id':'leaf','parent':'child','start':-200,'duration':600};
    final all=[root,child,leaf];
    expect(timelineEffectiveStart(all,leaf),0);
    expect(timelineClippedHead(all,leaf),200);
    root['start']=100;expect(timelineClippedHead(all,leaf),300);
    expect(leaf['start'],-200);
  });

  test('right tail clipped by all ancestors without changing nodes',(){
    final root=<String,dynamic>{'id':'root','parent':null,'start':100,'duration':400};
    final child=<String,dynamic>{'id':'child','parent':'root','start':200,'duration':800};
    final leaf=<String,dynamic>{'id':'leaf','parent':'child','start':300,'duration':600};
    final all=[root,child,leaf];
    expect(timelineClippedTail(all,leaf),400);
    root['duration']=100;expect(timelineClippedTail(all,leaf),600);
    root['duration']=1000;expect(timelineClippedTail(all,leaf),0);
    expect(leaf['duration'],600);
  });

  final lanes=[<String,dynamic>{'id':'a'},<String,dynamic>{'id':'b'}];
  Map<String,dynamic> item(String id,String? parent,String lane,int start,{bool folder=true,int duration=100})=>{'id':id,'parent':parent,'lane':lane,'start':start,'duration':duration,'asset':folder?null:'asset'};
  final nodes=[item('f',null,'a',100,duration:400),item('g','f','b',150,duration:300),item('x','g','a',180,folder:false),item('z',null,'b',20,folder:false)];
  const tops=<Object,double>{'a':0,'b':48};
  test('expansion leaves root lanes fixed and is bounded by folder clip',(){
    final rows=timelineScopeRows(nodes,lanes,null);
    expect(rows.map((r)=>r.key),[(null,'a'),(null,'b')]);
    final panels=timelineFolderOverlays(nodes,lanes,null,{'f','g'},tops,0,1000,48);
    expect(panels.map((p)=>p.folder['id']),['f','g']);
    expect((panels[0].start,panels[0].end,panels[0].top),(100,500,43.0));
    expect((panels[1].start,panels[1].end,panels[1].top),(150,450,134.0));
    expect(tops['b'],48);expect(timelineFolderOverlays(nodes,lanes,null,{'g'},tops,0,1000,48),isEmpty);
  });
  test('overlay geometry follows parent move and clipping at both viewport edges',(){
    final moved=[for(final n in nodes)if(n['id']=='f'||n['id']=='g'||n['id']=='x')<String,dynamic>{...n,'start':(n['start'] as int)+200} else n];
    final panels=timelineFolderOverlays(moved,lanes,null,{'f','g'},tops,350,200,48);
    expect((panels.first.start,panels.first.end),(350,550));
    expect((panels.last.start,panels.last.end),(350,550));
    expect(tops['b'],48);
  });
  test('root and overlay lane capture stay in their own scope',(){
    final rows=timelineScopeRows(nodes,lanes,null);
    final targets=timelineLaneTargets(rows,lanes,nodes.first,[nodes.first]);
    expect(targets,{0:0,1:1});
    final g=TimelineGesture(id:'f',ids:['f'],revision:1,start:100,duration:400,ticksPerPixel:1,trim:false,visibleLaneTargets:targets)..verticalPixels=48;
    expect(g.command['lane_delta'],1);
    expect(timelineLaneTargets(rows,lanes,nodes.last,[nodes.last]),{0:0,-1:-1});
    expect(timelineLaneTargets(rows,lanes,nodes.first,[nodes.first,nodes.last]),{0:0});
    final panel=timelineFolderOverlays(nodes,lanes,null,{'f'},tops,0,1000,48).single;
    expect(timelineLaneTargets(panel.rows,lanes,nodes[1],[nodes[1]]),{0:0,-1:-1});
  });
  test('existing transform channel rows offset lane drag but folders do not',(){
    final rows=timelineScopeRows(nodes,lanes,null);
    expect(timelineLaneTargets(rows,lanes,nodes.first,[nodes.first],afterRowUnits:{rows.first.key:7}),{0:0,8:1});
    expect(timelineLaneTargets(rows,lanes,nodes.last,[nodes.last],afterRowUnits:{rows.first.key:7}),{0:0,-8:-1});
  });
  test('locked destination lanes are not valid',(){
    final locked=[lanes.first,{...lanes.last,'locked':true}];
    final rows=timelineScopeRows(nodes,locked,null);
    expect(timelineLaneTargets(rows,locked,nodes.first,[nodes.first]),{0:0});
  });
  test('two separate folders share the same lane without inserting extra rows',(){
    final all=[...nodes,item('second',null,'a',600,duration:200),item('music','second','b',620,folder:false)];
    final panels=timelineFolderOverlays(all,lanes,null,{'f','second'},tops,0,1000,48);
    expect(panels.map((p)=>(p.start,p.end,p.top)),[(100,500,43.0),(600,800,43.0)]);
    expect(timelineScopeRows(all,lanes,null).length,2);
  });
  test('clip movement saturates at 0 and preserves group offsets',(){
    final g=TimelineGesture(id:'a',ids:['a','b'],revision:1,start:200,duration:100,ticksPerPixel:10,trim:false,minMoveDelta:-120,maxMoveDelta:500)..pixels=-90;
    expect(g.delta,-120);expect(g.command['delta'],-120);expect(120+g.delta,0);expect(200+g.delta,80);
    g.pixels=100;expect(g.delta,500);
    final single=TimelineGesture(id:'a',ids:['a'],revision:1,start:200,duration:100,ticksPerPixel:10,trim:false)..pixels=-50;
    expect(single.delta,-200);single.pixels=-19;expect(single.delta,-190);
  });
  test('left scale anchors right edge and floors signed child offsets',(){
    final g=TimelineGesture(id:'f',ids:['f'],revision:1,start:100,duration:400,ticksPerPixel:1,trim:true,leftTrim:true,allowExtend:true,minTrimDuration:2)..pixels=200;
    expect(g.trimmedStart,300);expect(g.trimmedDuration,200);
    expect(timelineScaleTick(100,100,400,200,newStart:300),300);
    expect(timelineScaleTick(500,100,400,200,newStart:300),500);
    expect(timelineScaleTick(99,100,400,200,newStart:300),299);
    g.pixels=-500;expect(g.trimmedStart,0);expect(g.trimmedDuration,500);
  });
  test('folder root stack outranks descendant lane',(){
    final all=[item('front',null,'a',0),item('back',null,'b',0),item('frontLeaf','front','b',0,folder:false),item('backLeaf','back','a',0,folder:false)];
    final byId=<Object?,Map<String,dynamic>>{for(final n in all)n['id']:n};
    final order=<Object?,int>{for(var i=0;i<all.length;i++)all[i]['id']:i};
    final laneOrder=<Object?,int>{'a':0,'b':1};
    expect(compareTimelineStackPaths(timelineStackPath(all[2],byId,laneOrder,order),timelineStackPath(all[3],byId,laneOrder,order)),greaterThan(0));
  });
  test('focused folder and empty expanded folder allow placement',(){
    expect(timelineScopeRows(nodes,lanes,'f').map((r)=>r.key),[('f','a'),('f','b')]);
    final panel=timelineFolderOverlays([item('empty',null,'a',0)],lanes,null,{'empty'},tops,0,1000,48).single;
    expect(panel.rows.map((r)=>r.key),[('empty','a')]);
  });
}
