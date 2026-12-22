import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/scene_key_track846.dart';
import 'package:avs_next/scene_rigid_bake872.dart';

void main(){
  testWidgets('Physics preview previews a stack of rotating active boxes on a selected passive box',(t)async{
    Json body(String id,String shape,{required bool angular,bool passive=false, bool wide=false})=>{
      'id':id,'asset':'mesh','name':id,'start':0,'source_in':240,'duration':1800,'parent':'scene','lane':'l',
      'legacy':{if(passive)'scene_pose_v1':{'location':[0.0,0.0,-.25]},'rigid_body_settings881':{
        'body_type':passive?'passive':'active','shape':shape,'mass':1,'restitution':0,'friction':.7,'angular_dynamics':angular,
        'half_extents':wide?[5,5,.25]:[.5,.5,.5],'velocity':[0,0,0]}}};
    final box=body('box','box',angular:true),middle=body('middle','box',angular:true),top=body('top','box',angular:true),support=body('support','box',angular:false,passive:true,wide:true);
    final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],
      'nodes':[{'id':'scene','asset':null,'folder_kind':'scene','start':0,'duration':5000,'parent':null,'lane':'l'},box,middle,top,support],
      'assets':[{'id':'mesh','kind':'model3d','path':'fixture.avsm','legacy':{'mesh_profile':true}}]};
    final state=<String,dynamic>{'project':project,'tick':60,'revision':4,'selection':['box','middle','top'],'preview':[{'id':'box'},{'id':'middle'},{'id':'top'},{'id':'support'}]};
    final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
    expect(session.focus.setFolder('scene','scene'),isTrue);
    final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>true,
      seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
    final calls=<Json>[];
    await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:state,
      transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
      registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},
      execute:(_)=>state,command:calls.add,select:(_,__){},child:Scaffold(body:SceneRigidBakePanel872(
      folder:'scene',node:box,track:sceneKeyTrack846(project,'box')!,
      pose:{'location':[0.0,0.0,.5]},enabled:true,models:[support],extraBodies:[
      RigidSubject877(middle,sceneKeyTrack846(project,'middle')!,{'location':[0.0,0.0,1.505]}),
      RigidSubject877(top,sceneKeyTrack846(project,'top')!,{'location':[.08,0.0,2.51]})])))));
    await t.tap(find.byType(ExpansionTile).first);await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('rigid-interactions881')));await t.pumpAndSettle();
    final toggle=find.byKey(const ValueKey(('rigid-angular-preview885','box')));
    expect(t.widget<SwitchListTile>(toggle).value,isTrue);
    final mode=find.descendant(of:find.byKey(const ValueKey('rigid-world-output882')),matching:find.text('\u30d7\u30ec\u30d3\u30e5\u30fc'));
    await t.tap(mode);await t.pumpAndSettle();
    final floor=find.byKey(const ValueKey('rigid-world-floor881'));
    expect(t.widget<SwitchListTile>(floor).value,isFalse);
    expect(find.byKey(const ValueKey('rigid-scene-passive-count883')),findsOneWidget);
    await t.runAsync(()async{
      await t.tap(find.byKey(const ValueKey('rigid-world-bake881')));
      await t.pump();
      for(var i=0;i<150&&calls.isEmpty;i++){
        await Future<void>.delayed(const Duration(milliseconds:20));await t.pump();
      }
    });
    await t.pumpAndSettle();
    expect(calls.single['op'],'set_scene_rigid_preview882');
    final edits=(calls.single['edits'] as List).cast<Map>();
    expect(edits.length,3);
    for(final edit in edits){
      expect(edit['settings881']['angular_dynamics'],true);
      final curve=(edit['curves']['rotation_z'] as List).cast<Map>();
      expect(curve.first['tick'],300);
      expect(curve.last['value'].abs(),lessThan(3));
    }
    final height=(edits.last['curves']['location_z'] as List).last['value'] as num;
    expect(height,closeTo(2.50,.035));
    await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
  });
}
