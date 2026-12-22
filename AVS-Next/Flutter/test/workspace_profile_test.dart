import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workspace_profile.dart';
import 'package:avs_next/dock_tree.dart';
import 'package:avs_next/dock_identity.dart';
import 'package:avs_next/floating_docks.dart';
import 'package:avs_next/timeline_gesture.dart';

void main(){
 test('transient folder scopes survive workspace edits per dock and prune stale IDs',(){
   final old={('source','タイムライン'):'folder-a',('source',secondaryTimelineDock):'folder-c',('other','タイムライン'):'folder-b',('stale','タイムライン'):'missing'};
   bool hasFolder(String id)=>id!='missing';
   final copy=editDockFolderScopes(old,'source','duplicate',name:'copy',hasFolder:hasFolder,hasDock:(_,__)=>true);
   expect(copy[('copy','タイムライン')],'folder-a');expect(copy[('copy',secondaryTimelineDock)],'folder-c');
   final renamed=editDockFolderScopes(copy,'copy','rename',name:'renamed',hasFolder:hasFolder,hasDock:(_,__)=>true);
   final deleted=editDockFolderScopes(renamed,'source','delete',hasFolder:hasFolder,hasDock:(w,d)=>w!='other'&&d!='not-present');
   expect(deleted,{('renamed','タイムライン'):'folder-a',('renamed',secondaryTimelineDock):'folder-c'});
   expect(old.length,4);
 });
 test('secondary timeline settings follow workspace lifecycle without aliasing',(){
   final raw=<String,dynamic>{'preset':'custom','layouts':{'custom':['タイムライン',secondaryTimelineDock],'編集':['タイムライン']},'inactiveSplits':[],'timelineViews':{'custom':const TimelineViewSettings(zoom:2).toJson()},'secondaryTimelineViews':{'custom':const TimelineViewSettings(zoom:8).toJson()}};
   final copy=editWorkspaceProfile(raw,'custom','duplicate',name:'copy',builtins:{'編集'});
   expect(copy['secondaryTimelineViews']['copy']['zoom'],8);
   copy['secondaryTimelineViews']['copy']['zoom']=4;
   expect(copy['secondaryTimelineViews']['custom']['zoom'],8);
   final renamed=editWorkspaceProfile(copy,'copy','rename',name:'renamed',builtins:{'編集'});
   expect(renamed['secondaryTimelineViews'].containsKey('copy'),false);
   expect(renamed['secondaryTimelineViews']['renamed']['zoom'],4);
   final deleted=editWorkspaceProfile(renamed,'renamed','delete',builtins:{'編集'});
   expect(deleted['secondaryTimelineViews'].containsKey('renamed'),false);
   expect(deleted['timelineViews']['custom']['zoom'],2);
   expect(raw['secondaryTimelineViews']['custom']['zoom'],8);
 });
 test('two timeline placements preserve distinct settings and accept old bundles',(){
   final names=['タイムライン',secondaryTimelineDock];
   final b=WorkspaceBundle('dual timeline',names,DockNode.initial(names,2),[],const TimelineViewSettings(zoom:2),secondaryTimeline:const TimelineViewSettings(zoom:4,captureLane:false));
   final raw=b.toJson();final restored=WorkspaceBundle.parse(jsonDecode(jsonEncode(raw)),names);
   expect(restored.timeline.zoom,2);expect(restored.secondaryTimeline.zoom,4);expect(restored.secondaryTimeline.captureLane,false);
   final old=Map<String,dynamic>.of(raw)..remove('secondaryTimeline');
   expect(WorkspaceBundle.parse(old,names).secondaryTimeline.zoom,1);
   expect(()=>WorkspaceBundle.parse({...raw,'secondaryTimeline':{}},names),throwsFormatException);
 });
 test('retired preview slots are pruned and unknown slots still fail validation',(){
   final names=['プレイビュー',...extraPreviewDocks];
   final prefs={for(var i=0;i<names.length;i++)names[i]:PreviewViewSettings(preferGpu:i.isOdd,showHints:i<4)};
   final bundle=WorkspaceBundle('eight',names,DockNode.initial(names,2),[],const TimelineViewSettings(),previews:prefs);
   final restored=WorkspaceBundle.parse(jsonDecode(jsonEncode(bundle.toJson())),names);
   expect(restored.docks,['プレイビュー']);
   expect(restored.previews.keys,['プレイビュー']);
   expect(restored.previews['プレイビュー']!.toJson(),prefs['プレイビュー']!.toJson());
   expect(()=>PreviewViewSettings.parseDocks({'プレイビュー 9':const PreviewViewSettings().toJson()}),throwsFormatException);
 });
 test('primary preview preferences remain while the retired copy is pruned',(){
   const first=PreviewViewSettings(),second=PreviewViewSettings(preferGpu:true,showHints:false);
   final names=['プレイビュー','プレイビュー 2'];
   final bundle=WorkspaceBundle('dual',names,DockNode.initial(names,2),[],const TimelineViewSettings(),previews:{names[0]:first,names[1]:second});
   final restored=WorkspaceBundle.parse(jsonDecode(jsonEncode(bundle.toJson())),names);
   expect(restored.docks,['プレイビュー']);
   expect(restored.previews[names[0]]!.toJson(),first.toJson());
   expect(restored.previews.containsKey(names[1]),false);
 });
 test('old bundle prunes retired dock geometry but retains active layout, floats and ComfyUI',(){
   const active=['2Dモデリング','ComfyUI互換','プレイビュー'];
   final all=[...active,...retiredDocks];
   final floats=[
    const FloatingDock('ComfyUI互換',Rect.fromLTWH(24,40,420,380)),
    const FloatingDock('2D素材管理',Rect.fromLTWH(50,60,420,380)),
   ];
   final tree=DockNode.initial(all.where((n)=>!floats.any((f)=>f.name==n)).toList(),2);
   final old=WorkspaceBundle('移行',all,tree,floats,const TimelineViewSettings(zoom:2),
    sizes:{'2Dモデリング':540,'2D属性':420},widths:{'プレイビュー':1.5,'プレイビュー 8':2});
   final next=WorkspaceBundle.parse(jsonDecode(jsonEncode(old.toJson())),active);
   expect(next.docks,active);expect(next.tree!.names.toSet(),{'2Dモデリング','プレイビュー'});
   expect(next.floating.map((f)=>f.toJson()),[floats.first.toJson()]);
   expect(next.sizes,{'2Dモデリング':540});expect(next.widths,{'プレイビュー':1.5});
   expect(next.timeline.zoom,2);expect(old.docks,all);
   final reopen=WorkspaceBundle.parse(next.toJson(),active);
   expect(reopen.toJson(),next.toJson());
 });
 test('workspace tab move preserves values, boundaries and JSON order',(){
   final source=<String,List<String>>{'素材':['素材プール'],'編集':['タイムライン'],'DAW':['ミキサー']};
   final moved=moveWorkspaceTab(source,'編集',1);
   expect(moved.keys.toList(),['素材','DAW','編集']);
   expect(identical(moved['編集'],source['編集']),isTrue);
   expect(source.keys.toList(),['素材','編集','DAW']);
   expect(moveWorkspaceTab(moved,'編集',1).keys.toList(),moved.keys.toList());
   expect(moveWorkspaceTab(moved,'素材',-1).keys.toList(),moved.keys.toList());
   expect(moveWorkspaceTab(moved,'編集',-1).keys.toList(),source.keys.toList());
   expect((jsonDecode(jsonEncode(moved)) as Map).keys.toList(),moved.keys.toList());
   expect(()=>moveWorkspaceTab(source,'unknown',1),throwsArgumentError);
   expect(()=>moveWorkspaceTab(source,'編集',2),throwsArgumentError);
 });
 test('pool filter and sort do not mutate source assets and persist in bundles',(){
   final assets=<Map<String,dynamic>>[{'id':'2','name':'Z','kind':'image'},{'id':'1','name':'A','kind':'image'},{'id':'3','name':'B','kind':'audio'}];
   const prefs=PoolViewSettings(kind:'image',sort:'name',showFolders:false);
   expect(prefs.visibleAssets(assets).map((a)=>a['id']).toList(),['1','2']);
   expect(assets.map((a)=>a['id']).toList(),['2','1','3']);
   expect(()=>PoolViewSettings.parse({...prefs.toJson(),'sort':'invalid'}),throwsFormatException);
   final b=WorkspaceBundle('pool',['素材プール'],const DockNode.leaf('素材プール'),[],const TimelineViewSettings(),pool:prefs);
   expect(WorkspaceBundle.parse(b.toJson(),['素材プール']).pool.toJson(),prefs.toJson());
   final old=b.toJson()..remove('pool');
   expect(WorkspaceBundle.parse(old,['素材プール']).pool.toJson(),const PoolViewSettings().toJson());
 });
 test('preview settings are independent and reject unknown dock or malformed boolean',(){
   const a=PreviewViewSettings();final b=a.copyWith(preferGpu:true,showHints:false);
   expect(a.preferGpu,false);expect(a.showHints,true);
   expect(PreviewViewSettings.parseDocks({'プレイビュー':b.toJson()})['プレイビュー']!.toJson(),b.toJson());
   expect(()=>PreviewViewSettings.parseDocks({'unknown':b.toJson()}),throwsFormatException);
   expect(()=>PreviewViewSettings.parse({'preferGpu':1,'showHints':true}),throwsFormatException);
   final bundle=WorkspaceBundle('preview',['プレイビュー'],const DockNode.leaf('プレイビュー'),[],const TimelineViewSettings(),previews:{'プレイビュー':b});
   expect(WorkspaceBundle.parse(jsonDecode(jsonEncode(bundle.toJson())),['プレイビュー']).previews['プレイビュー']!.toJson(),b.toJson());
 });
 final manifest={'id':'external.example.relay','title':'転送','apiVersion':1,'inputs':['image'],'outputs':['image'],'permissions':['asset.read','asset.publish'],'description':'素材参照','actionLabel':'送信','action':'relay'};
 test('named workspace and instance-specific settings survive round trip',(){
   final a=const TimelineViewSettings(),b=a.copyWith(zoom:4,captureLane:false,showTempo:true);
   expect(a.zoom,1);expect(a.captureLane,true);expect(a.showTempo,false);
   expect(TimelineViewSettings.parse(jsonDecode(jsonEncode(b.toJson()))).toJson(),b.toJson());
   expect(()=>checkedWorkspaceName('a/b'),throwsFormatException);
   expect(()=>TimelineViewSettings.parse({...b.toJson(),'zoom':9}),throwsFormatException);
 });
 test('layout bundle includes external relay and geometry; no project data',(){
   final b=WorkspaceBundle('歌唱編集',['タイムライン','external.example.relay'],const DockNode.leaf('タイムライン'),[const FloatingDock('external.example.relay',Rect.fromLTWH(10,20,300,400))],const TimelineViewSettings(zoom:2),manifests:[validateRelayManifest(manifest)]);
   final raw=jsonDecode(jsonEncode(b.toJson()));final parsed=WorkspaceBundle.parse(raw,['タイムライン']);
   expect(parsed.toJson(),b.toJson());
   expect(()=>WorkspaceBundle.parse({...raw,'project':{}},['タイムライン']),throwsFormatException);
   expect(()=>WorkspaceBundle.parse({...raw,'docks':['タイムライン','unknown']},['タイムライン']),throwsFormatException);
   expect(()=>validateRelayManifest({...manifest,'action':'exec'}),throwsFormatException);
   expect(()=>validateRelayManifest({...manifest,'permissions':['asset.read','network']}),throwsFormatException);
 });
 test('lane capture disabled affects gesture without touching timeline data',(){
   final g=TimelineGesture(id:'a',ids:['a'],revision:1,start:0,duration:100,ticksPerPixel:2,trim:false,minLaneDelta:0,maxLaneDelta:0)..verticalPixels=96;
   expect(g.laneDelta,0);expect(g.changed,false);
 });
 test('profile store writes immutable snapshots and retains five',()async{
   final d=await Directory.systemTemp.createTemp('avs-profile-');try{final s=WorkspaceProfileStore(d);for(var i=0;i<8;i++){await s.write(jsonEncode({'schema':4,'index':i}));}final files=await s.list();expect(files.length,5);expect((await s.read(files.first))['index'],7);expect((await s.read(files.last))['index'],3);}finally{await d.delete(recursive:true);}
 });
 test('identical saves preserve recovery history and numeric order',()async{
   final d=await Directory.systemTemp.createTemp('avs-profile-order-');try{
     final s=WorkspaceProfileStore(d);
     await File('${d.path}/layout-9.json').writeAsString('9');
     await File('${d.path}/layout-10.json').writeAsString('10');
     expect((await s.list()).first.path,endsWith('layout-10.json'));
     await s.write('{"index":1}');
     for(var i=0;i<8;i++){await s.write('{"index":1}');}
     expect((await s.list()).length,3);
     expect((await s.read((await s.list()).first))['index'],1);
   }finally{await d.delete(recursive:true);}
 });
 test('concurrent writes are queued and failure does not poison next save',()async{
   final d=await Directory.systemTemp.createTemp('avs-profile-queue-');try{
     final s=WorkspaceProfileStore(d);
     await Future.wait([for(var i=0;i<8;i++)s.write(jsonEncode({'index':i}))]);
     expect((await s.list()).length,5);
     expect((await s.read((await s.list()).first))['index'],7);
     await expectLater(s.write(List.filled(maxProfileBytes+1,'x').join()),throwsStateError);
     await s.write('{"index":8}');
     expect((await s.read((await s.list()).first))['index'],8);
   }finally{await d.delete(recursive:true);}
 });
 test('direct workspace drop preserves profiles and original order',(){
   final a=<String,List<int>>{'A':[1],'B':[2],'C':[3]};
   final b=dropWorkspaceTab(a,'C','A');
   expect(b.keys,['C','A','B']);expect(a.keys,['A','B','C']);expect(identical(b['C'],a['C']),true);
   expect(dropWorkspaceTab(a,'A','C').keys,['B','C','A']);
   expect(dropWorkspaceTab(a,'A','A').keys,a.keys);
   expect(()=>dropWorkspaceTab(a,'X','A'),throwsArgumentError);
 });
}
