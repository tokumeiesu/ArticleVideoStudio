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
  testWidgets('Physics panel bakes a collision as trimmed position curves and persists per-body settings',(t)async{
    final a=<String,dynamic>{'id':'a','asset':'mesh','name':'Ball A','start':0,'source_in':100,'duration':1600,'parent':'folder','lane':'l',
      'legacy':{'rigid_body_settings881':{'shape':'sphere','mass':2,'restitution':0.4,'friction':0.3,
      'half_extents':[.5,.5,.5],'velocity':[3,0,0]}}};
    final b=<String,dynamic>{'id':'b','asset':'mesh','name':'Box B','start':100,'source_in':300,'duration':1400,'parent':'folder','lane':'l',
      'legacy':{'rigid_body_settings881':{'shape':'box','mass':1,'restitution':0.4,'friction':0.3,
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
    await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:state,
      transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
      registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},
      execute:(_)=>state,command:commands.add,select:(_,__){},child:Scaffold(body:SceneRigidBakePanel872(
        folder:'folder',node:a,track:sceneKeyTrack846(project,'a')!,
        pose:{'location':[-1.5,0.25,.5]},enabled:true,
        extraBodies:[RigidSubject877(b,sceneKeyTrack846(project,'b')!,{'location':[0.0,0.25,.5]})])))));
    await t.tap(find.byType(ExpansionTile).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('rigid-interactions881')));
    await t.pumpAndSettle();
    final mass=find.byKey(const ValueKey('rigid-world-a-mass'));
    String value(Finder x)=>t.widget<EditableText>(find.descendant(of:x,matching:find.byType(EditableText))).controller.text;
    expect(value(mass),'2');
    final bake=find.byKey(const ValueKey('rigid-world-bake881'));
    await t.enterText(mass,'-2');
    await t.tap(bake);
    await t.pumpAndSettle();
    expect(commands,isEmpty);
    expect(find.byKey(const ValueKey('rigid-world-error881')),findsOneWidget);
    await t.enterText(mass,'2');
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
    expect(call['op'],'set_scene_rigid_bake877');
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
    await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
  });
}

