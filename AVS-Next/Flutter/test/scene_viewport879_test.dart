import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/blender_tools844.dart';
import 'package:avs_next/blender_navigation842.dart';
import 'package:avs_next/modeling_scene.dart';
import 'package:avs_next/scene_rigid_bake872.dart';
import 'package:avs_next/scene_rigid_motion873.dart';
void main(){
 test('zoom is bidirectional at frame-all; bounds and world measurement',(){
   expect(blenderSceneWheel842(1,-120),greaterThan(1));
   expect(blenderSceneWheel842(1,120),lessThan(1));
   expect(blenderSceneWheel842(7,-1000),blenderViewportMax879);
   expect(blenderSceneWheel842(.1,1000),blenderViewportMin879);
   expect(blenderSceneView842('zoomIn',35,-25,1).zoom,1.2);
   expect(blenderPanCenter842(20,0,50,0,0),[-.4,0,0]);
   expect(sceneMeasureDistance879([2,-1,5],[5,3,5]),5);
 });
 test('clear currently chosen placement channel only',(){
   final command=sceneClearCommand879('scene',4,[
    {'id':'cube','legacy':{'scene_pose_v1':{'location':[1,2,3],'rotation':[4,5,6],'scale':[1,2,3]}}}
   ],'rotation')!;
   final pose=command['edits'][0]['pose'];
   expect(pose['rotation'],[0,0,0]);expect(pose['location'],[1,2,3]);expect(pose['scale'],[1,2,3]);
   expect(sceneClearCommand879('scene',4,[{'id':'cube'}],'location'),isNull);
 });
 test('geometry-derived box support follows actual floor normal; sphere is an envelope',(){
   final xyz=<List<double>>[for(final x in [-2.0,2.0])for(final z in [1.0,5.0])[x,0.0,z]];
   final center=[0.0,0.0,3.0], up=[0.0,0.0,1.0];
   expect(rigidExtentFromGeometry879(xyz,center,up,RigidCollision873.box),2);
   expect(rigidExtentFromGeometry879(xyz,center,up,RigidCollision873.sphere),closeTo(2.8284,.001));
   expect(rigidExtentFromGeometry879(xyz,center,[.6,0.0,.8],RigidCollision873.box),closeTo(2.8,.001));
 });
 testWidgets('nine object groups with real callbacks and additional edit tool',(t)async{
   final calls=<String>[];const ids=['select','cursor','move','rotate','scale','transform','annotate','measure','add'];
   await t.pumpWidget(MaterialApp(home:Scaffold(body:BlenderToolShelf844(edit:false,enabled:true,selected:'select',
    hidden:const {'box'},actions:{for(final id in ids)id:()=>calls.add(id)}))));
   for(final id in ids){final f=find.byKey(ValueKey('blender-shelf-$id'));expect(f,findsOneWidget);
     await t.ensureVisible(f);await t.tap(f);await t.pump();}
   expect(calls,ids);
   await t.pumpWidget(MaterialApp(home:Scaffold(body:BlenderToolShelf844(edit:true,enabled:true,selected:'select',
    actions:{'edge_slide':()=>calls.add('edge_slide')}))));
   final edge=find.byKey(const ValueKey('blender-shelf-edge_slide'));await t.ensureVisible(edge);await t.tap(edge);await t.pump();
   expect(calls.last,'edge_slide');
 });
}
