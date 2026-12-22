import 'dart:io';
import 'dart:convert';
import 'package:avs_next/modeling_scene.dart' show sceneVertexWorld;
import 'package:avs_next/scene_rigid_hull_mesh887.dart';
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
 for(final shape in ['box','hull']){
  testWidgets('Physics preview with animated box versus shape-derived hull: $shape',(t)async{
    final tmp=Directory.systemTemp.createTempSync('avs-hull890-');
    addTearDown(()=>tmp.deleteSync(recursive:true));
    final path=tmp.uri.resolve('wedge.avsm').toFilePath();
    File(path).writeAsStringSync(jsonEncode({'schema':2,'primitive':'cube','rotation':[0,0,0],'scale':[1,1,1],'rgb':[170,130,250],
      'vertices':[[-2,-.75,1.65],[-2,-.75,-1.65],[2,-.75,1.65],[2,-.75,-1.65],[2,.75,1.65],[2,.75,-1.65]],
      'faces':[[1,3,2],[1,2,0],[0,2,4],[1,5,3],[2,3,5],[2,5,4],[0,4,5],[0,5,1]]}));

    Json body(String id,String shape,{required bool angular,bool passive=false, bool wide=false})=>{
      'id':id,'asset':'mesh','name':id,'start':0,'source_in':240,'duration':1800,'parent':'scene','lane':'l',
      'legacy':{if(passive)'scene_pose_v1':{'location':[0.0,0.0,-.25]},'rigid_body_settings881':{
        'body_type':passive?'passive':'active','shape':shape,'mass':1,'restitution':0,'friction':.12,'angular_dynamics':angular,
        'half_extents':wide?[5,5,.25]:[.5,.5,.5],'velocity':[0,0,0]}}};
    final ball=body('ball','sphere',angular:false),box=body('box','box',angular:true);
    final floor=body('floor','box',angular:false,passive:true,wide:true);
    final support=body('support',shape,angular:false,passive:true);
    support['path']=path;
    (support['legacy'] as Map)['scene_pose_v1']={'location':[.2,-.15,.75],'scale':[1.0,.8,1.0],'rotation':[0,0,12]};
    (support['legacy']['rigid_body_settings881'] as Map)['half_extents']=[2.6,1.32,.75];
    (support['legacy']['rigid_body_settings881'] as Map)['kinematic']=true;
    support['legacy']['scene_curves851']={
      'location_z':[{'tick':500,'value':.75},{'tick':1300,'value':1.10}],
      'rotation_y':[{'tick':500,'value':0.0},{'tick':1300,'value':4.0}],
      'scale_x':[{'tick':500,'value':1.3},{'tick':1300,'value':1.3}],
    };

    for(final b in [ball,box]){
      (b['legacy']['rigid_body_settings881'] as Map)['half_extents']=[.25,.25,.25];
    }
    final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],
      'nodes':[{'id':'scene','asset':null,'folder_kind':'scene','start':0,'duration':5000,'parent':null,'lane':'l'},ball,box,support,floor],
      'assets':[{'id':'mesh','kind':'model3d','path':'fixture.avsm','legacy':{'mesh_profile':true}}]};
    final state=<String,dynamic>{'project':project,'tick':60,'revision':4,'selection':['box','ball'],'preview':[{'id':'box'},{'id':'ball'},{'id':'support'},{'id':'floor'}]};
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
      pose:{'location':[-.35,.65,2.5]},enabled:true,models:[support,floor],worldVertex:sceneVertexWorld,
      extraBodies:[RigidSubject877(ball,sceneKeyTrack846(project,'ball')!,{'location':[-.35,-.65,2.5]})])))));
    if(shape=='hull'){
      await t.runAsync(()async{
        final h=(await rigidMeshColliders887([support],project,60,1799,sceneVertexWorld)).single;
        final p=h.hullVertices!.first;
        expect(p[0],closeTo(-2.6,1e-8));
        expect(p[1],closeTo(-.75,1e-8));
        expect(p[2],closeTo(1.32,1e-8));
        expect(h.kinematicPoses!.first.position,[.2,.75,.15]);
        expect(h.kinematicPoses!.last.position,[.2,1.10,.15]);
        expect(h.kinematicPoses!.last.orientation,isNot(h.kinematicPoses!.first.orientation));
      });
    }
    await t.tap(find.byType(ExpansionTile).first);await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('rigid-interactions881')));await t.pumpAndSettle();
    final toggle=find.byKey(const ValueKey(('rigid-angular-preview885','box')));
    expect(t.widget<SwitchListTile>(toggle).value,isTrue);
    final mode=find.descendant(of:find.byKey(const ValueKey('rigid-world-output882')),matching:find.text('\u30d7\u30ec\u30d3\u30e5\u30fc'));
    await t.tap(mode);await t.pumpAndSettle();
    final implicitFloor=find.byKey(const ValueKey('rigid-world-floor881'));
    expect(t.widget<SwitchListTile>(implicitFloor).value,isFalse);
    expect(find.byKey(const ValueKey('rigid-889-animated-count')),findsOneWidget);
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
    expect(edits.length,2);
    final byId={for(final e in edits)e['id']:e};
    expect(byId['box']!['curves']['rotation_z'],isA<List>());
    expect(byId['ball']!['curves']['rotation_z'],isNull);
    for(final update in edits){
      final height=(update['curves']['location_z'] as List).last['value'] as num;
      final x=(update['curves']['location_x'] as List).last['value'] as num;
      print([shape,update['id'],x,height]);
      if(shape=='box'){expect(height,inInclusiveRange(1.95,2.25));expect(x,closeTo(-.35,.40));}
      else{expect(height,lessThan(1.3));expect(x,lessThan(-.65));}
    }
    await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
  });
 }
}
