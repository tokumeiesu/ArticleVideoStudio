import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/rigid_angular885.dart';
import 'package:avs_next/rigid_rotation884.dart';
import 'package:avs_next/scene_key_track846.dart';
import 'package:avs_next/scene_rigid_bake872.dart';
import 'package:avs_next/scene_rigid_world881.dart';

void main(){
  test('Euler samples rebuild scene pose across gimbal and the 180° wrap',(){
    List<double> near=[21,87,173];
    for(final a in [[21.0,88.0,175.0],[21.0,90.0,177.0],[21.0,92.0,179.0],[21.0,94.0,181.0],
      [21.0,92.0,-179.0],[21.0,90.0,-179.0]]){
      final b=rigidSolverOrientation884(a), angles=rigidBlenderEuler885(b,near), rebuilt=rigidSolverOrientation884(angles);
      for(var i=0;i<3;i++){
        expect(((angles[i]-near[i]+180)%360-180).abs(),lessThan(8));
        for(var j=0;j<3;j++)expect(rebuilt[i][j],closeTo(b[i][j],1e-8));
      }
      near=angles;
    }
  });
  test('position and angular samples share trimmed endpoints and protect authored axis keys',(){
    final body=RigidBody881(id:'active',shape:RigidShape881.box,position:[0,0,0],
      halfExtents:[.5,.5,.5],angularDynamics:true,angularVelocity:[0,1,0]);
    final frames=RigidWorld881(bodies:[body],gravity:[0,0,0]).bake(durationSeconds:.8,outputHz:30);
    final p=rigidWorldCurves881(frames,'active',300,800,1000);
    final a=rigidAngularCurves885(frames,'active',300,800,1000,[0,0,0]);
    expect(a['rotation_z']!.last.value.abs(),greaterThan(30));
    for(final k in a.values){
      expect(k.map((v)=>v.tick),p['location_x']!.map((v)=>v.tick));
      expect(k.every((v)=>v.shortest),isTrue);
    }
  });
  testWidgets('Physics preview writes position and angular curves for an off-center strike',(t)async{
    Json body(String id,String shape,{required bool angular,required List<double> velocity})=>{
      'id':id,'asset':'mesh','name':id,'start':0,'source_in':240,'duration':1800,'parent':'scene','lane':'l',
      'legacy':{'rigid_body_settings881':{
        'body_type':'active','shape':shape,'mass':1,'restitution':.3,'friction':.4,'angular_dynamics':angular,
        'half_extents':shape=='sphere'?[.25,.25,.25]:[.5,.5,.5],'velocity':velocity}}};
    final box=body('box','box',angular:true,velocity:[0,0,0]),ball=body('ball','sphere',angular:false,velocity:[3,0,0]);
    final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],
      'nodes':[{'id':'scene','asset':null,'folder_kind':'scene','start':0,'duration':5000,'parent':null,'lane':'l'},box,ball],
      'assets':[{'id':'mesh','kind':'model3d','path':'fixture.avsm','legacy':{'mesh_profile':true}}]};
    final state=<String,dynamic>{'project':project,'tick':60,'revision':4,'selection':['box','ball'],'preview':[{'id':'box'},{'id':'ball'}]};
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
      pose:{'location':[0.0,0.0,0.0]},enabled:true,extraBodies:[
      RigidSubject877(ball,sceneKeyTrack846(project,'ball')!,{'location':[-1.7,.33,0.0]})])))));
    await t.tap(find.byType(ExpansionTile).first);await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('rigid-interactions881')));await t.pumpAndSettle();
    final toggle=find.byKey(const ValueKey(('rigid-angular-preview885','box')));
    expect(t.widget<SwitchListTile>(toggle).value,isTrue);
    final mode=find.descendant(of:find.byKey(const ValueKey('rigid-world-output882')),matching:find.text('プレビュー'));
    await t.tap(mode);await t.pumpAndSettle();
    final floor=find.byKey(const ValueKey('rigid-world-floor881'));
    await t.ensureVisible(floor);await t.tap(floor);await t.pumpAndSettle();
    final gravity=find.byKey(const ValueKey('rigid-world-gravity881'));
    await t.ensureVisible(gravity);await t.enterText(gravity,'0');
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
    expect(edits.first['settings881']['angular_dynamics'],true);
    final curve=(edits.first['curves']['rotation_z'] as List).cast<Map>();
    expect(curve.first['tick'],300);expect(curve.last['value'].abs(),greaterThan(1));
    expect(edits.last['curves'].containsKey('rotation_z'),isFalse);
    await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
  });
}
