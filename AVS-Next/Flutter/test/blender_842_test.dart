import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/blender_navigation842.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/gpu_frame.dart';
import 'package:avs_next/mesh_editor.dart';
import 'package:avs_next/modeling_docks.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';

void main(){
 test('Blender mesh primitives have real indexed geometry and round-trip AVSM',(){
  final fixtures=Platform.environment['AVS_842_FIXTURES'];
  for(final (id,v,f,euler) in [('plane',4,2,1),('cone',33,62,2),('torus',576,1152,0)]){
   final d=MeshDocument.createPrimitive842(id),q=MeshDocument.parse(d.toJson());
   expect(q.vertices.length,v);expect(q.faces.length,f);
   expect(q.vertices.length-q.edges.length+q.faces.length,euler);
   for(final triangle in q.faces){
    final n=MeshDocument.normal(q.vertices,triangle);expect(MeshDocument.dot(n,n),greaterThan(1e-12));
   }
   final incidences=<(int,int),List<int>>{};
   for(final tri in q.faces){for(var i=0;i<3;i++){
     final a=tri[i],b=tri[(i+1)%3],edge=a<b?(a,b):(b,a);
     incidences.putIfAbsent(edge,()=>[]).add(a<b?1:-1);
   }}
   if(id!='plane')expect(incidences.values.every((x)=>x.length==2&&x.first+x.last==0),isTrue);
   if(fixtures!=null)File('$fixtures/$id.avsm').writeAsStringSync(jsonEncode(q.toJson()));
   final combined=MeshDocument.initial().appendPrimitive(id);
   expect(combined.vertices.length,8+v);expect(combined.faces.length,12+f);
  }
 });
 test('Blender view mapping preserves modifiers and only uses number row in Edit Mode',(){
  expect(blenderSceneAction842(LogicalKeyboardKey.numpad1),'front');
  expect(blenderSceneAction842(LogicalKeyboardKey.numpad1,ctrl:true),'back');
  expect(blenderSceneAction842(LogicalKeyboardKey.numpad7,ctrl:true),'bottom');
  expect(blenderSceneAction842(LogicalKeyboardKey.digit2),isNull);
  expect(blenderSceneAction842(LogicalKeyboardKey.digit2,editing:true),'edge');
  expect(blenderSceneAction842(LogicalKeyboardKey.keyZ,alt:true,shift:true),'overlays');
  expect(blenderSceneView842('orbitUp',0,87,.7).pitch,90);
  expect(blenderSceneWheel842(.5,-120),greaterThan(.5));
  expect(blenderPanCenter842(92,46,92,0,0),[-1,.5,0]);
 });
 testWidgets('workbench navigation and previous tool entrances share one viewport',(t)async{
  t.view.physicalSize=const Size(1400,900);t.view.devicePixelRatio=1;
  addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  var camera=0;
  await t.pumpWidget(MaterialApp(home:Scaffold(body:MeshEditor(
    initial:MeshDocument('cube',[0,0,0],[1,1,1],[155,155,155]),
    onApply:(_)async{},workbenchOutliner:const Text('Scene tree'),onCameraView:()=>camera++,
  ))));
  await t.pumpAndSettle();
  final view=find.byKey(const ValueKey('workbench-viewport931')),rect=t.getRect(view);
  final painted=find.byWidgetPredicate((w)=>w is CustomPaint&&w.painter is MeshPainter&&
    (w.painter as MeshPainter).workbenchGrid);
  MeshPainter painter()=>t.widget<CustomPaint>(painted).painter! as MeshPainter;
  expect(painter().solidPreview,isTrue);
  final center=t.getCenter(view);
  await t.tapAt(center,kind:PointerDeviceKind.mouse);await t.pump();
  await t.sendKeyEvent(LogicalKeyboardKey.numpad7);await t.pump();
  expect(painter().view.pitch,90);
  await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);await t.sendKeyEvent(LogicalKeyboardKey.numpad7);await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);await t.pump();
  expect(painter().view.pitch,-90);
  final zoom=painter().view.zoom;
  await t.sendEventToBinding(PointerScrollEvent(position:center,scrollDelta:const Offset(0,-120),kind:PointerDeviceKind.mouse));
  await t.pump();expect(painter().view.zoom,greaterThan(zoom));
  final before=painter().view;
  await t.sendKeyEvent(LogicalKeyboardKey.numpad0);await t.pump();
  expect(camera,1);expect(painter().view,before);
  await t.tap(find.byKey(const ValueKey('blender-shelf-annotate')));await t.pump();
  await t.dragFrom(center,const Offset(35,20));await t.pump();
  expect(find.text('注釈: ドラッグして描画'),findsOneWidget);
  await t.tap(find.byKey(const ValueKey('blender-shelf-measure')));await t.pump();
  await t.tapAt(center);await t.pump();
  await t.tapAt(center+const Offset(24,12));await t.pump();
  expect(find.textContaining('距離: '),findsOneWidget);
  expect(t.getRect(view),rect);expect(painter().view,before);
  expect(find.byType(GpuLivePreview),findsNothing);
  expect(find.text('3Dシーン GPU'),findsNothing);
 });
 
 testWidgets('ordinary ModelingDock Add menu creates each new mesh through its shared binding',(t)async{
  final added=<String>[],jobs=ProductionJobs();
  final state=<String,dynamic>{'revision':1,'tick':0,'selection':<String>[],
    'project':<String,dynamic>{'tick_rate':1000,'nodes':<Json>[],'lanes':<Json>[],'assets':<Json>[]} };
  final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
  final transport=ProjectTransport(readState:()=>state,canPlay:()=>true,seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
  await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:state,transfers:ProjectTransfer(session),focus:session.focus,
    changeFolderFocus:(_,__)=>false,registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},execute:(_)=>state,command:(_){},select:(_,__){},
    modeling:ModelingBindings(save:(_,__,___,____,_____)async{},createPrimitive:added.add,create:(){},importObj:(){},importGltf:(){},export:(_,__){}),
    child:const Scaffold(body:ModelingDock('viewport')))));
  await t.pumpAndSettle();
  for(final label in ['平面','円錐','トーラス']){
    await t.tap(find.text('追加'));await t.pumpAndSettle();
    await t.tap(find.text('メッシュ ▸ $label'));await t.pumpAndSettle();
  }
  expect(added,['plane','cone','torus']);
  await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
 });
}
