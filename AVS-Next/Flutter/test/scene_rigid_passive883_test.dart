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
import 'package:avs_next/scene_rigid_world881.dart';

final _ball=<String,dynamic>{'id':'ball','asset':'mesh','name':'Ball','start':100,'source_in':320,'duration':3100,'parent':'folder','lane':'l'};
Json _slab({int start=0,int duration=5000,bool animated=false})=>{'id':'slab','asset':'mesh','name':'Slab',
  'start':start,'source_in':0,'duration':duration,'parent':'folder','lane':'l',
  if(animated)'transform_keys':[{'tick':0}],
  'legacy':{'scene_pose_v1':{'location':[3,0,1]},'rigid_body_settings881':{
    'body_type':'passive','shape':'box','mass':1,'restitution':0,'friction':.6,'half_extents':[1,1,.5],'velocity':[0,0,0]}}};
Json _project(Json slab)=>{'tick_rate':1000,'nodes':[
  {'id':'folder','asset':null,'folder_kind':'scene','start':0,'duration':5000,'parent':null,'lane':'l'},_ball,slab],
  'assets':[{'id':'mesh','kind':'model3d','path':'fixture.avsm','legacy':{'mesh_profile':true}}],
  'lanes':[{'id':'l'}]};
void main(){
  test('saved passive keeps its world placement and does not acquire velocity or keys',(){
    final slab=_slab(),project=_project(slab);
    final bodies=rigidSceneColliders883([slab],project,400,2400);
    expect(bodies.single.dynamic,isFalse);expect(bodies.single.shape,RigidShape881.box);
    expect(bodies.single.position,[3,1,0]);
    expect(bodies.single.halfExtents,[1,.5,1]);
    final world=RigidWorld881(bodies:[...bodies,RigidBody881(id:'ball',shape:RigidShape881.sphere,
      position:[3,4,0],halfExtents:[.5,.5,.5],restitution:0)]);
    final frames=world.bake(durationSeconds:2);
    expect(frames.last.positions['ball']![1],closeTo(2,.02));
    expect(frames.last.positions['slab'],[3,1,0]);
  });
  test('nonoverlapping passive clips are omitted; partial scope and animated geometry are rejected',(){
    final a=_slab(start:3000,duration:1000);
    expect(rigidSceneColliders883([a],_project(a),400,2400),isEmpty);
    final b=_slab(start:0,duration:1200);
    expect(()=>rigidSceneColliders883([b],_project(b),400,2400),throwsFormatException);
    final c=_slab(animated:true);
    expect(()=>rigidSceneColliders883([c],_project(c),400,2400),throwsFormatException);
  });
  testWidgets('physics dialog hits a saved passive model without selecting it or baking its keys',(t)async{
    final slab=_slab(),project=_project(slab);
    final state=<String,dynamic>{'project':project,'tick':400,'revision':7,'selection':['ball'],
      'preview':[{'id':'ball'},{'id':'slab'}]};
    final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
    expect(session.focus.setFolder('scene','folder'),isTrue);
    final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>true,
      seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
    final calls=<Json>[];
    await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:state,
      transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
      registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},
      execute:(_)=>state,command:calls.add,select:(_,__){},child:Scaffold(body:SceneRigidBakePanel872(
      folder:'folder',node:_ball,track:sceneKeyTrack846(project,'ball')!,
      pose:{'location':[3.0,0.0,4.0]},enabled:true,models:[_ball,slab])))));
    await t.tap(find.byType(ExpansionTile).first);await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('rigid-interactions881')));await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('rigid-scene-passive-count883')),findsOneWidget);
    final plane=t.widget<SwitchListTile>(find.byKey(const ValueKey('rigid-world-floor881')));
    expect(plane.value,isFalse);
    await t.runAsync(()async{
      await t.tap(find.byKey(const ValueKey('rigid-world-bake881')));
      await t.pump();
      for(var i=0;i<150&&calls.isEmpty;i++){
        await Future<void>.delayed(const Duration(milliseconds:20));
        await t.pump();
      }
    });
    await t.pumpAndSettle();
    final edits=(calls.single['edits'] as List).cast<Map>();
    expect(edits.single['id'],'ball');
    expect(edits.single['settings881']['body_type'],'active');
    final z=(edits.single['curves']['location_z'] as List).cast<Map>();
    expect(z.first['tick'],620);
    expect(z.last['value'],closeTo(2,.02));
    expect(slab['legacy']['scene_curves851'],isNull);
    await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
  });
}
