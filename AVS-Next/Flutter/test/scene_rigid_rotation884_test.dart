import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/mesh_editor.dart' show MeshView;
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/scene_key_track846.dart';
import 'package:avs_next/scene_object_transform.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/rigid_rotation884.dart';
import 'package:avs_next/scene_rigid_bake872.dart';
import 'package:avs_next/scene_rigid_world881.dart';

Json passive(double tilt)=>{'id':'ramp','asset':'mesh','name':'Ramp','parent':'scene','lane':'l',
  'start':0,'source_in':0,'duration':3000,'legacy':{
    'scene_pose_v1':{'location':[0,0,0],'rotation':[0,tilt,0],'scale':[2,1,1]},
    'rigid_body_settings881':{'body_type':'passive','shape':'box','mass':1,
      'restitution':0,'friction':.0,'half_extents':[2,2,.25],'velocity':[0,0,0]}}};
Json project(Json ramp)=>{'tick_rate':1000,'nodes':[
  {'id':'scene','asset':null,'start':0,'duration':3000,'parent':null},ramp],
  'assets':[{'id':'mesh','kind':'model3d','legacy':{'mesh_profile':true}}],'lanes':[{'id':'l'}]};
void main(){
  test('display axes use the same fixed Euler order as the viewport and a right-handed basis',(){
    expect(rigidSolverOrientation884([0,0,0]),[[1,0,0],[0,1,0],[0,0,1]]);
    final s=math.sqrt(.5), v=rigidSolverOrientation884([0,45,0]);
    expect(v[0][0],closeTo(s,1e-12)); expect(v[0][1],closeTo(-s,1e-12));
    expect(v[1][0],closeTo(s,1e-12)); expect(v[1][1],closeTo(s,1e-12));
    final q=rigidSolverOrientation884([90,0,90]);
    expect(q[1][0],closeTo(1,1e-12));expect(q[1][1],closeTo(0,1e-12));
    expect(()=>rigidSolverOrientation884([double.nan,0,0]),throwsFormatException);
  });
  test('simulator gets the saved pose, local extents and mirrored slope on the actual passive-scene path',(){
    List<double> last(double tilt){
      final n=passive(tilt);
      final box=rigidSceneColliders883([n],project(n),0,1000).single;
      expect(box.halfExtents,[2,.25,2]); // visual scale is independent of explicit dimensions
      expect(box.dynamic,false);
      final ball=RigidBody881(id:'falling',shape:RigidShape881.sphere,
        position:[0,1.4,0],halfExtents:[.25,.25,.25],restitution:0,friction:0);
      return RigidWorld881(bodies:[box,ball]).bake(durationSeconds:.85).last.positions['falling']!;
    }
    final flat=last(0),right=last(25),left=last(-25);
    expect(flat[0],closeTo(0,1e-10));expect(flat[1],closeTo(.5,.02));
    expect(right[0],greaterThan(.2));expect(left[0],lessThan(-.2));
    expect(right[0],closeTo(-left[0],1e-8));expect(right[1],closeTo(left[1],1e-8));
  });
  testWidgets('Object R/Y, then Passive scene shape affects the shared Physics preview',(t)async{
    final focus=FocusNode();addTearDown(focus.dispose);
    final overlay=GlobalKey<SceneObjectTransformOverlayState>(),cmds=<Json>[];
    const origin=<double>[0,0,0];
    await t.pumpWidget(MaterialApp(home:Scaffold(body:Focus(
      focusNode:focus,
      onKeyEvent:(_,e)=>overlay.currentState?.key(e)??KeyEventResult.ignored,
      child:SceneObjectTransformOverlay(key:overlay,projection:const SceneViewProjection(origin,1,MeshView()),
        target:SceneObjectTransformTarget(identity:'ramp',origin:origin,orientation:origin,
          operations:const {'rotate'},
          command:(op,axis,value)=>sceneGroupTransformCommand('scene',7,['ramp'],op,axis,value,origin)),
        requestFocus:focus.requestFocus,onCommit:cmds.add,onPreview:(_,__){})))));
    focus.requestFocus();await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.keyR);await t.sendKeyEvent(LogicalKeyboardKey.keyY);
    await t.sendKeyEvent(LogicalKeyboardKey.digit2,character:'2');
    await t.sendKeyEvent(LogicalKeyboardKey.digit5,character:'5');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(cmds.single['operation'],'rotate_y');expect(cmds.single['amount'],25);
    final ramp=passive((cmds.single['amount'] as num).toDouble());
    final sphere=<String,dynamic>{'id':'ball','asset':'mesh','name':'Ball','parent':'scene','lane':'l',
      'start':0,'duration':1900,'source_in':200};
    final m=project(ramp);(m['nodes'] as List).add(sphere);
    final state=<String,dynamic>{'project':m,'tick':100,'revision':8,'selection':['ball'],
      'preview':[{'id':'ball'},{'id':'ramp'}]};
    final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
    expect(session.focus.setFolder('scene','scene'),isTrue);
    final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>true,
      seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
    final calls=<Json>[];
    await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:state,
      transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
      registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},
      execute:(_)=>state,command:calls.add,select:(_,__){},child:Scaffold(body:SceneRigidBakePanel872(
      folder:'scene',node:sphere,track:sceneKeyTrack846(m,'ball')!,
      pose:{'location':[0.0,0.0,1.4]},enabled:true,models:[sphere,ramp])))));
    await t.tap(find.byType(ExpansionTile).first);await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('rigid-interactions881')));await t.pumpAndSettle();
    final ctrl=find.descendant(of:find.byKey(const ValueKey('rigid-world-output882')),matching:find.text('プレビュー'));
    await t.tap(ctrl);await t.pumpAndSettle();
    await t.runAsync(()async{
      await t.tap(find.byKey(const ValueKey('rigid-world-bake881')));
      await t.pump();
      for(var i=0;i<150&&calls.isEmpty;i++){
        await Future<void>.delayed(const Duration(milliseconds:20));
        await t.pump();
      }
    });
    await t.pumpAndSettle();
    expect(calls.single['op'],'set_scene_rigid_preview882');
    final edits=(calls.single['edits'] as List).cast<Map>();
    expect(edits.single['id'],'ball');expect(edits.single['curves']['location_x'].first['tick'],300);
    expect(edits.single['curves']['location_x'].last['value'],greaterThan(.2));
    await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
  });
}
