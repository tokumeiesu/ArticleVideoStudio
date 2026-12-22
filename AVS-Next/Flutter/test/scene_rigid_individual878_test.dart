import 'dart:convert';
import 'dart:io';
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
import 'package:avs_next/scene_key_track846.dart';
import 'package:avs_next/scene_rigid_bake872.dart';

void main(){
 for(final custom in [false,true]){
 testWidgets('normal bake dialog: selected bodies, passive plane, trim, individual settings = $custom',(t)async{
  final dir=Directory.systemTemp.createTempSync('avs_RIGID877_');
  addTearDown(()=>dir.deleteSync(recursive:true));
  final file=File('${dir.path}/floor.avsm')..writeAsStringSync(jsonEncode(MeshDocument.createPrimitive842('plane').toJson()));
  final a=<String,dynamic>{'id':'a','asset':'b','name':'Ball A','start':0,'source_in':100,'duration':6000,'parent':'folder','lane':'l'};
  final b=<String,dynamic>{'id':'b','asset':'b','name':'Ball B','start':100,'source_in':300,'duration':4000,'parent':'folder','lane':'l'};
  final floor=<String,dynamic>{'id':'surface','asset':'f','name':'QA Floor','start':0,'source_in':0,'duration':6000,
   'parent':'folder','lane':'l','path':file.path};
  final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'l'}],'nodes':[
   {'id':'folder','asset':null,'folder_kind':'scene','start':0,'duration':6000,'parent':null,'lane':'l'},a,b,floor],
   'assets':[for(final id in ['b','f']){'id':id,'kind':'model3d','path':file.path,'legacy':{'mesh_profile':true}}],
  };
  final state=<String,dynamic>{'project':project,'selection':['a','b'],'tick':200,'revision':9,
   'preview':[{'id':'a'},{'id':'b'},{'id':'surface'}]};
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
     pose:{'location':[0.0,0.0,2.0]},enabled:true,models:[a,b,floor],worldVertex:sceneVertexWorld,
     extraBodies:[RigidSubject877(b,sceneKeyTrack846(project,'b')!,{'location':[0.25,0.0,3.0]})])))));
  await t.tap(find.byType(ExpansionTile).first);await t.pumpAndSettle();
  expect(find.textContaining('2 体を同じ'),findsOneWidget);
  await t.tap(find.byType(TextButton).first);await t.pumpAndSettle();
  final duration=find.byKey(const ValueKey(('rigid-parameter877','終了まで（秒）')));
  String durationText()=>t.widget<TextFormField>(duration).controller?.text ??
    t.widget<EditableText>(find.descendant(of:duration,matching:find.byType(EditableText))).controller.text;
  final original=durationText();
  expect(double.parse(original),closeTo(3.899,.00001));
  await t.tap(find.byKey(const ValueKey('rigid-collider-source875')));await t.pumpAndSettle();
  await t.tap(find.text('シーンの平面を選択').last);await t.pumpAndSettle();
  expect(durationText(),original);
  await t.tap(find.byKey(const ValueKey('rigid-collider-picker875')));await t.pumpAndSettle();
  await t.tap(find.text('QA Floor').last);await t.pumpAndSettle();
  if(custom){
    final pick=find.byKey(const ValueKey('rigid-body-picker878'));
    await t.ensureVisible(pick);await t.pumpAndSettle();
    await t.tap(pick);await t.pumpAndSettle();
    await t.tap(find.text('Ball B').last);await t.pumpAndSettle();
    final toggle=find.byKey(const ValueKey(('rigid-override878','b')));
    await t.ensureVisible(toggle);await t.pumpAndSettle();await t.tap(toggle);await t.pumpAndSettle();
    final vx=find.byKey(const ValueKey(('rigid-body-axis878','b',0)));
    await t.ensureVisible(vx);await t.pumpAndSettle();
    await t.enterText(vx,'0.1');await t.pumpAndSettle();
    final restitution=find.byKey(const ValueKey(('rigid-body-field878','b','物体の反発（0〜1）')));
    await t.ensureVisible(restitution);await t.pumpAndSettle();await t.enterText(restitution,'0.0');await t.pumpAndSettle();
    await t.ensureVisible(pick);await t.pumpAndSettle();await t.tap(pick);await t.pumpAndSettle();
    await t.tap(find.text('Ball A').last);await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(find.byKey(const ValueKey(('rigid-override878','a')))).value,isFalse);
  }
  final bake=find.text('ベイク');
  await t.runAsync(()async{
    await t.tap(bake);await t.pump();
    for(var i=0;i<40&&commands.isEmpty;i++){await Future<void>.delayed(const Duration(milliseconds:20));await t.pump();}
  });
  await t.pumpAndSettle();
  final call=commands.single;
  expect(call['op'],'set_scene_rigid_bake877');
  expect(call['expected_tick'],200);
  expect(call['expected_revision'],9);
  expect(call['end_tick'],4099);
  final edits=(call['edits'] as List).cast<Map>();
  expect(edits.map((e)=>e['id']),['a','b']);
  List<Map> z(int i)=>(edits[i]['curves']['location_z'] as List).cast<Map>();
  expect([z(0).first['tick'],z(1).first['tick']],[300,400]);
  expect([z(0).first['value'],z(1).first['value']],[2.0,3.0]);
  expect([z(0).last['tick'],z(1).last['tick']],[4199,4299]);
  if(custom){
    expect(edits[0]['curves'].containsKey('location_x'),isFalse);
    expect(edits[1]['curves'].containsKey('location_x'),isTrue);
    final x=(edits[1]['curves']['location_x'] as List).cast<Map>();
    expect(x.last['value'],greaterThan(x.first['value'] as num));
  }
  await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
 });
 }
}
