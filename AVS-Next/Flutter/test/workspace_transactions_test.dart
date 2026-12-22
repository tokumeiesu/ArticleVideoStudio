import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workspace_profile.dart';
void main(){
 Map<String,dynamic> fixture()=>{'schema':4,'preset':'DAW','layouts':{'編集':['タイムライン'],'DAW':['タイムライン'],'custom':['タイムライン']},'dockSizes':{'custom':{'タイムライン':480}},'dockWidths':{},'floatingLayouts':{},'splitLayouts':{'custom':null},'timelineViews':{'custom':const TimelineViewSettings(zoom:3).toJson()},'columnSettings':{},'heightSettings':{},'inactiveSplits':['custom'],'externalDocks':[]};
 test('preview preferences are cloned, renamed and removed with workspace',(){
   final original=fixture();original['previewViews']={'custom':{'プレイビュー':const PreviewViewSettings(preferGpu:true).toJson()}};
   final copy=editWorkspaceProfile(original,'custom','duplicate',name:'copy',builtins:{'編集','DAW'});
   copy['previewViews']['copy']['プレイビュー']['preferGpu']=false;
   expect(copy['previewViews']['custom']['プレイビュー']['preferGpu'],true);
   final renamed=editWorkspaceProfile(copy,'copy','rename',name:'new',builtins:{'編集','DAW'});
   expect(renamed['previewViews']['new']['プレイビュー']['preferGpu'],false);
   final deleted=editWorkspaceProfile(renamed,'new','delete',builtins:{'編集','DAW'});
   expect(deleted['previewViews'].keys,['custom']);
 });
 final builtins={'編集','DAW'};
 test('duplicate copies effective DAW defaults without sharing settings',(){final original=fixture();final copy=editWorkspaceProfile(original,'DAW','duplicate',name:'歌唱',builtins:builtins);expect(copy['timelineViews']['歌唱'],const TimelineViewSettings().toJson());copy['layouts']['歌唱'].add('ミキサー');expect(copy['layouts']['DAW'],['タイムライン']);expect(original['layouts'].containsKey('歌唱'),false);});
 test('duplicate copies explicit DAW conductor settings without sharing them',(){
   final original=fixture();original['timelineViews']['DAW']=const TimelineViewSettings(showTempo:true,showChord:true).toJson();
   final copy=editWorkspaceProfile(original,'DAW','duplicate',name:'歌唱',builtins:builtins);
   expect(copy['timelineViews']['歌唱'],original['timelineViews']['DAW']);
   copy['timelineViews']['歌唱']['showTempo']=false;
   expect(copy['timelineViews']['DAW']['showTempo'],isTrue);
 });
 test('rename and delete move every local setting, protect builtins',(){final original=fixture();final renamed=editWorkspaceProfile(original,'custom','rename',name:'new',builtins:builtins);expect(renamed['dockSizes']['new']['タイムライン'],480);expect(renamed['timelineViews']['new']['zoom'],3);expect(renamed['inactiveSplits'],['new']);expect(renamed['layouts'].keys.toList(),['編集','DAW','new']);final removed=editWorkspaceProfile(renamed,'new','delete',builtins:builtins);expect(removed['preset'],'編集');expect(removed['dockSizes'],isEmpty);expect(removed['inactiveSplits'],isEmpty);expect(()=>editWorkspaceProfile(original,'DAW','delete',builtins:builtins),throwsFormatException);expect(()=>editWorkspaceProfile(original,'custom','rename',name:'DAW',builtins:builtins),throwsFormatException);});
 test('recover newest valid full profile, not merely valid JSON',()async{final d=await Directory.systemTemp.createTemp('avs-recover-');try{final store=WorkspaceProfileStore(d);await store.write(jsonEncode(fixture()));await store.write('{"schema":99}');await store.write('{');final files=await store.list();final used=await recoverWorkspaceProfile(store,files,(raw){if(raw['schema']!=4)throw const FormatException('schema');});expect(used.path,files.last.path);expect(await store.list(),hasLength(3));}finally{await d.delete(recursive:true);}});
}
