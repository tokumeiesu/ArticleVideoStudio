import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/modeling_scene.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/scene_rigid_motion873.dart';
void main(){
 test('lasso respects a concave boundary; a continuous circle stroke selects between samples',(){
   final l=[const Offset(0,0),const Offset(60,0),const Offset(60,20),const Offset(20,20),const Offset(20,60),const Offset(0,60)];
   expect(meshLassoContains880(l,const Offset(10,40)),true);
   expect(meshLassoContains880(l,const Offset(45,40)),false);
   expect(meshCircleStrokeContains880([const Offset(0,0),const Offset(80,0)],const Offset(40,5),8),true);
   expect(meshCircleStrokeContains880([const Offset(0,0),const Offset(80,0)],const Offset(40,12),8),false);
 });
 testWidgets('object Properties axis locks send live common placement commands',(t)async{
   final n=<String,dynamic>{'id':'cube','asset':'mesh','name':'Cube','start':0,'source_in':0,'duration':5000,'parent':'folder','lane':'l','legacy':{'scene_manual_locks880':1}};
   final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],'nodes':[
     {'id':'folder','asset':null,'folder_kind':'scene','start':0,'duration':5000,'parent':null,'lane':'l'},n],
     'assets':[{'id':'mesh','kind':'model3d','path':'cube.avsm'}]};
   final state=<String,dynamic>{'project':project,'tick':0,'revision':9,'selection':['cube'],'preview':[{'id':'cube'}]};
   final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});session.focus.setFolder('scene','folder');
   final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>true,
     seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
   final submitted=<Json>[];
   await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:state,
     transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
     registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},execute:(_)=>state,
     command:submitted.add,select:(_,__){},child:Scaffold(body:SingleChildScrollView(child:ScenePosePanel(
       folder:'folder',models:[n],compact:true))))));
   final lock=find.byKey(const ValueKey(('axis-lock880','location',0)));
   await t.ensureVisible(lock);await t.tap(lock);await t.pumpAndSettle();
   expect(submitted.single,{'op':'set_scene_manual_lock880','folder':'folder','ids':['cube'],'channel':'location','axis':0,'locked':false,'expected_revision':9});
   final y=find.byKey(const ValueKey(('axis-lock880','location',1)));
   await t.ensureVisible(y);await t.tap(y);await t.pumpAndSettle();
   expect(submitted.last['locked'],true);expect(submitted.last['axis'],1);
   await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
 });
 test('coarser bake keeps start/end and actual floor contact while reducing ordinary keys',(){
   final ticks=RigidBakeSamples880(24,3).between(0,1000,1000).toList();
   expect(ticks,[125,250,375,500,625,750,875]);
   final drift=RigidBakeSamples880(24,1).between(0,1000,1000).toList();
   expect(drift.last,958);expect(drift.length,23);
   final dense=rigidMotion873(first:100,last:2100,rate:1000,position:[0,0,2],velocity:[0,0,0],
     plane:0,gravity:10,restitution:.25,friction:.3,collision:RigidCollision873.origin,extent:0);
   final sparse=rigidMotion873(first:100,last:2100,rate:1000,position:[0,0,2],velocity:[0,0,0],
     plane:0,gravity:10,restitution:.25,friction:.3,collision:RigidCollision873.origin,extent:0,cadence:const RigidBakeSamples880(30,5));
   final a=dense.values.single,b=sparse.values.single;
   expect(b.first.tick,100);expect(b.last.tick,2100);expect(b.length,lessThan(a.length/2));
   expect(b.any((k)=>k.tick==732&&k.value.abs()<.0001),true);
 });
}
