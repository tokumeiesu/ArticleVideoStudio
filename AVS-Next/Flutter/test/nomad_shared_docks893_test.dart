
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_registry.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/modeling_docks.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';

void main() {
  for(final newPreset in [false,true]) testWidgets('Nomad stroke uses same model and timeline; new preset: $newPreset', (t) async {
    final dir=Directory.systemTemp.createTempSync('avs_nomad893_');
    addTearDown(()=>dir.deleteSync(recursive:true));
    final original=newPreset?MeshDocument.createPrimitive842('sphere'):MeshDocument.initial().edit(primitive:'sphere',rotation:[0,0,0]);
    expect(original.vertices.length,newPreset?482:62);
    final sourcePath=dir.uri.resolve('source.avsm').toFilePath();
    final afterPath=dir.uri.resolve('after.avsm').toFilePath();
    final bytes=jsonEncode(original.toJson());
    File(sourcePath).writeAsStringSync(bytes);
    final model=<String,dynamic>{'id':'actor','name':'Shared sphere','asset':'avsm','parent':'scene',
      'lane':'layer','start':200,'source_in':120,'duration':4400,
      'legacy':{'scene_pose_v1':{'location':[0.0,0.0,0.0],'rotation':[0.0,0.0,0.0],'scale':[1.0,1.0,1.0]}}};
    final asset=<String,dynamic>{'id':'avsm','name':'Sphere','kind':'model3d','path':sourcePath,'legacy':{'mesh_profile':true}};
    final placementBefore=jsonEncode(model);
    final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'layer','name':'Layer'}],
      'nodes':[{'id':'scene','name':'Shared scene','asset':null,'folder_kind':'scene',
        'lane':'layer','start':0,'duration':6000,'parent':null},model],
      'assets':[asset]};
    final state=<String,dynamic>{'project':project,'revision':7,'tick':900,
      'selection':['actor'],'preview':[{'id':'actor','scene_pose':model['legacy']['scene_pose_v1']}]};
    final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
    expect(session.focus.setFolder('scene','scene'),isTrue);
    final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>true,seekCore:(_){},
      changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
    final ops=<String>[];
    MeshDocument? edited;
    final bindings=ModelingBindings(
      save:(doc,id,folder,rev,path)async{
        expect([id,folder,rev,path],['actor','scene',7,sourcePath]);
        expect(state['tick'],900);
        edited=doc;
        File(afterPath).writeAsStringSync(jsonEncode(doc.toJson()));
        asset['path']=afterPath;
        state['revision']=8;
      },createPrimitive:(_){},create:(){},importObj:(){},importGltf:(){},export:(_,__){},sceneTree:null);
    void command(Json cmd) {
      final op=cmd['op'] as String;ops.add(op);
      if(op=='undo'){asset['path']=sourcePath;state['revision']=9;}
      if(op=='redo'){asset['path']=afterPath;state['revision']=10;}
    }
    Future<void> loadDock(String id) async {
      final factory=dockRegistration(id,[])!.builder!;
      await t.pumpWidget(MaterialApp(home:DockServices(
        transport:transport,snapshot:Map.of(state),transfers:ProjectTransfer(session),focus:session.focus,
        changeFolderFocus:(_,__)=>false,registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,
        selectAsset:(_){},execute:(_)=>state,command:command,select:(_,__){},modeling:bindings,
        child:Scaffold(body:factory(id)))));
      await t.runAsync(()async{
        for(var i=0;i<50;i++){
          await Future<void>.delayed(const Duration(milliseconds:15));
          await t.pump();
          if(find.byType(MeshEditor).evaluate().isNotEmpty||
             find.byKey(const ValueKey('nomad-893-viewport')).evaluate().isNotEmpty)break;
        }
      });
      await t.pumpAndSettle();
    }
    const blender='3Dプリミティブ',nomad='nomad_sculpt';
    await loadDock(blender);
    expect(t.widget<MeshEditor>(find.byType(MeshEditor)).initial.vertices,original.vertices);
    await loadDock(nomad);
    final pane=find.byKey(const ValueKey('nomad-893-viewport'));
    expect(pane,findsOneWidget);
    final center=t.getCenter(pane);
    final st=t.getSize(pane);
    await t.runAsync(()async{
      final touch=await t.startGesture(center-Offset(st.width*.055,0),kind:PointerDeviceKind.touch);
      for(var i=0;i<8;i++){await touch.moveBy(Offset(st.width*.014,0));await t.pump(const Duration(milliseconds:16));}
      await touch.up();
      for(var i=0;i<60&&edited==null;i++){await Future<void>.delayed(const Duration(milliseconds:15));await t.pump();}
    });
    await t.pumpAndSettle();
    expect(edited,isNotNull);
    expect(edited!.vertices,isNot(original.vertices));
    expect(edited!.vertices.length,original.vertices.length);expect(edited!.smoothAngle,original.smoothAngle);
    expect(jsonEncode(model),placementBefore);
    expect(state['tick'],900);
    expect(File(sourcePath).readAsStringSync(),bytes);
    await loadDock(blender);
    expect(t.widget<MeshEditor>(find.byType(MeshEditor)).initial.vertices,edited!.vertices);
    command({'op':'undo'});await loadDock(blender);
    expect(t.widget<MeshEditor>(find.byType(MeshEditor)).initial.vertices,original.vertices);
    command({'op':'redo'});await loadDock(blender);
    expect(t.widget<MeshEditor>(find.byType(MeshEditor)).initial.vertices,edited!.vertices);
    expect(jsonEncode(model),placementBefore);
    expect(t.takeException(),isNull);
    await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
  });
}
