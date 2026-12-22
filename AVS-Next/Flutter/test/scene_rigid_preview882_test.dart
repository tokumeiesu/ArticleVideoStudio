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
  testWidgets('Physics preview can be replaced and cleared without changing the project',(t)async{
    final a=<String,dynamic>{'id':'a','asset':'mesh','name':'Ball A','start':0,'source_in':100,'duration':1600,'parent':'folder','lane':'l',
      'legacy':{'scene_pose_v1':{'location':[-1.5,0.25,.5]},'rigid_body_settings881':{'shape':'sphere','mass':2,'restitution':0.4,'friction':0.3,
      'half_extents':[.5,.5,.5],'velocity':[3,0,0]}}};
    final b=<String,dynamic>{'id':'b','asset':'mesh','name':'Box B','start':100,'source_in':300,'duration':1400,'parent':'folder','lane':'l',
      'legacy':{'scene_pose_v1':{'location':[0.0,0.25,.5]},'rigid_body_settings881':{'shape':'box','mass':1,'restitution':0.4,'friction':0.3,
      'half_extents':[.5,.3,.5],'velocity':[0,0,0]}}};
    final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],
      'nodes':[{'id':'folder','asset':null,'folder_kind':'scene','start':0,'duration':1800,'parent':null,'lane':'l'},a,b],
      'assets':[{'id':'mesh','kind':'model3d','path':'fixture.avsm','legacy':{'mesh_profile':true}}]};
    final state=<String,dynamic>{'project':project,'selection':['a','b'],'tick':200,'revision':9,
      'preview':[{'id':'a'},{'id':'b'}]};
    final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
    expect(session.focus.setFolder('scene','folder'),isTrue);
    final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>true,
       seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
    final commands=<Json>[];
    void command(Json call){
      commands.add(call);
      if(call['op']=='set_scene_rigid_preview882'){
        state['scene_rigid_preview882']={
          'folder':'folder','start_tick':call['expected_tick'],'end_tick':call['end_tick'],'body_count':2,'body_ids':['a','b'],
        };
      }
      if(call['op']=='clear_scene_rigid_preview882')state.remove('scene_rigid_preview882');
    }
    var poseFromPreview=false;
    Future<void> render()=>t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:state,
      transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
      registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},
      execute:(_)=>state,command:command,select:(_,__){},child:Scaffold(body:SceneRigidBakePanel872(
        folder:'folder',node:a,track:sceneKeyTrack846(project,'a')!,
        pose:{'location':poseFromPreview?[6.0,0.25,.5]:[-1.5,0.25,.5]},enabled:true,
        extraBodies:[RigidSubject877(b,sceneKeyTrack846(project,'b')!,{'location':[0.0,0.25,.5]})])))));
    await render();
    await t.tap(find.byType(ExpansionTile).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('rigid-interactions881')));
    await t.pumpAndSettle();
    final mode=find.byKey(const ValueKey('rigid-world-output882'));
    await t.tap(find.descendant(of:mode,matching:find.text('プレビュー')));
    await t.pumpAndSettle();
    final mass=find.byKey(const ValueKey('rigid-world-a-mass'));
    String value(Finder x)=>t.widget<EditableText>(find.descendant(of:x,matching:find.byType(EditableText))).controller.text;
    expect(value(mass),'2');
    final bake=find.byKey(const ValueKey('rigid-world-bake881'));
    await t.runAsync(()async {
      await t.tap(bake);
      await t.pump();
      for(var i=0;i<50&&commands.isEmpty;i++) {
        await Future<void>.delayed(const Duration(milliseconds:20));
        await t.pump();
      }
    });
    await t.pumpAndSettle();
    final call=commands.single;
    expect(call['op'],'set_scene_rigid_preview882');
    expect(call['expected_tick'],200);
    expect(call['end_tick'],1499);
    final edits=(call['edits'] as List).cast<Map>();
    expect(edits[0]['settings881']['mass'],2);
    expect(edits[1]['settings881']['shape'],'box');
    expect(edits[1]['settings881']['half_extents'],[.5,.3,.5]);
    List<Map> track(int i,String axis)=>(edits[i]['curves']['location_$axis'] as List).cast<Map>();
    expect(track(0,'x').first['tick'],300);
    expect(track(1,'x').first['tick'],400);
    expect(track(1,'x').last['tick'],1699);
    expect(track(1,'x').last['value'],greaterThan(.1)); // only Ball A starts moving
    expect(track(1,'y').first['value'],.25); // display axes preserved
    expect(track(1,'z').last['value'],closeTo(.5,.02));
    await render();await t.pumpAndSettle();
    final status=find.byKey(const ValueKey('rigid-world-preview-active882'));
    expect(status,findsOneWidget);
    expect(find.byKey(const ValueKey('rigid-world-preview-range882')),findsOneWidget);
    poseFromPreview=true;
    await render();await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('rigid-interactions881')));
    await t.pumpAndSettle();
    await t.tap(find.descendant(of:mode,matching:find.text('プレビュー')));
    await t.pumpAndSettle();
    await t.runAsync(()async {
      await t.tap(bake);await t.pump();
      for(var i=0;i<50&&commands.length<2;i++) {
        await Future<void>.delayed(const Duration(milliseconds:20));
        await t.pump();
      }
    });
    await t.pumpAndSettle();
    expect(commands.length,2);
    expect(commands.last['op'],'set_scene_rigid_preview882');
    expect(commands.last['edits'],call['edits']);
    expect(state['revision'],9);
    expect(a['legacy']['scene_curves851'],isNull);
    await render();await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('rigid-world-preview-clear882')));
    await t.pumpAndSettle();
    expect(commands.last['op'],'clear_scene_rigid_preview882');
    await render();await t.pumpAndSettle();
    expect(status,findsNothing);

    // Snapshot from a second calculation; a different scrub time must not change what is committed.
    command(call);
    state['tick']=900;
    state['selection']=['a'];
    await render();await t.pumpAndSettle();
    final commit=find.byKey(const ValueKey('rigid-world-preview-commit882'));
    expect(t.widget<TextButton>(commit).onPressed,isNull);
    state['selection']=['a','b'];
    await render();await t.pumpAndSettle();
    await t.tap(commit);
    await t.pumpAndSettle();
    expect(commands.last,{'op':'bake_scene_rigid_preview882','folder':'folder','expected_revision':9});
    await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
  });
}

