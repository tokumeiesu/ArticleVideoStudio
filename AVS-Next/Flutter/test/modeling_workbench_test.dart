import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:avs_next/modeling_scene.dart';
import 'package:avs_next/dock_tree.dart';
import 'package:avs_next/workspace_contract.dart';
import 'package:avs_next/modeling_chrome.dart';
import 'package:avs_next/mesh_editor.dart';

void main(){
  test('stock layout migration only; integrated 3D dock and shared timeline',(){
    const names=['3Dプリミティブ','シーンコレクション','3Dプロパティ','タイムライン'];
    const previous=DockNode.branch('vertical',.81,DockNode.branch('horizontal',.82,DockNode.leaf('3Dプリミティブ'),DockNode.branch('vertical',.38,DockNode.leaf('シーンコレクション'),DockNode.leaf('3Dプロパティ'))),DockNode.leaf('タイムライン'));
    expect(isPriorModelingDefault(names,previous),isTrue);
    expect(isPriorModelingDefault(names,previous.resize('0',.7)),isFalse);
    const compact=['3Dプリミティブ','シーンコレクション','タイムライン'];
    const compactTree=DockNode.branch('horizontal',.82,DockNode.branch('vertical',.81,DockNode.leaf('3Dプリミティブ'),DockNode.leaf('タイムライン')),DockNode.leaf('シーンコレクション'));
    expect(isPriorModelingDefault(compact,compactTree),isTrue);
    expect(isPriorModelingDefault(compact,null),isFalse);
    expect(isPriorModelingDefault(['3Dプリミティブ','タイムライン'],null),isFalse);
    expect(workspaceDefaults['3Dモデリング'],['3Dプリミティブ','nomad_sculpt','タイムライン']);
    expect(defaultWorkspaceTree('3Dモデリング')!.names,workspaceDefaults['3Dモデリング']);
    expect(dockRegistration('シーンコレクション',[]),isNull);
    expect(dockRegistration('3Dプロパティ',[]),isNotNull);
  });
  test('legacy world axes mapped without changing stored mesh coordinates',(){
    expect(modelingAxisVector(0),[1,0,0]);expect(modelingAxisVector(1),[0,0,-1]);expect(modelingAxisVector(2),[0,1,0]);
    expect(modelingGridAxes(0,0),(0,2));expect(modelingGridAxes(90,0),(1,2));expect(modelingGridAxes(0,90),(0,1));expect(modelingGridAxes(35,25),(0,1));
    expect(modelingViewLabel(0,0),'正面・平行投影');expect(modelingViewLabel(0,90),'上面・平行投影');
    const size=Size(1400,600);for(final v in [const MeshView(pitch:25,yaw:35),const MeshView(pitch:0,yaw:0),const MeshView(pitch:25,yaw:35,pan:Offset(1100,-420))]){
      final lines=modelingGridLines(size,(p)=>v.project(v.transform(p),size),v.yaw,v.pitch);
      expect(lines,isNotEmpty);expect(lines.length,lessThanOrEqualTo(1030));
      for(final l in lines){for(final q in [l.a,l.b]){expect(q.dx,inInclusiveRange(0,size.width));expect(q.dy,inInclusiveRange(0,size.height));}}
    }
  });
  testWidgets('desktop internal panels and compact touch tabs', (tester)async{
    Widget build(double w,double h)=>MaterialApp(home:Scaffold(body:Align(alignment:Alignment.topLeft,child:SizedBox(width:w,height:h,child:const ModelingWorkbench(viewport:Text('viewport'),outliner:Text('tree'),properties:Text('props'))))));
    await tester.pumpWidget(build(760,480));await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('tree')).dx,greaterThan(tester.getTopLeft(find.text('viewport')).dx));
    expect(tester.getTopLeft(find.text('props')).dy,greaterThan(tester.getTopLeft(find.text('tree')).dy));
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(build(420,420));await tester.pumpAndSettle();
    await tester.tap(find.text('アウトライナー'));await tester.pumpAndSettle();expect(find.text('tree'),findsOneWidget);
    await tester.tap(find.text('プロパティ'));await tester.pumpAndSettle();expect(find.text('props'),findsOneWidget);expect(tester.takeException(),isNull);
  });
  testWidgets('integrated editor shows actual controls and supports empty project grid painter',(tester)async{
    final doc=MeshDocument.initial().edit(rotation:[0,0,0]);
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:MeshEditor(initial:doc,onApply:(_)async{},workbenchOutliner:const Text('Scene tree'),workbenchPose:const Text('Pose'),workbenchRender:const Text('Camera')))));
    await tester.pumpAndSettle();expect(find.text('オブジェクトモード'),findsOneWidget);expect(find.byType(ModelingAxisGizmo),findsOneWidget);expect(find.text('Scene tree'),findsOneWidget);expect(tester.takeException(),isNull);
  });
  test('Blender world basis and camera orientation',(){
    expect(modelingWorldToMesh([1,2,3]),[1,3,-2]);
    final rotated=modelingRotate([0,0,-1],[90,0,0]);
    expect(rotated[0],closeTo(0,1e-10));expect(rotated[1],closeTo(1,1e-10));expect(rotated[2],closeTo(0,1e-10));
  });
  test('camera bank preserves active render settings while exposing inactive poses',(){
    final live={...defaultSceneRender(),'location':[1.0,2.0,3.0]};
    final other={...defaultSceneRender(),'location':[5.0,6.0,7.0]};
    final root={'legacy':{'scene_render_v1':live,'scene_camera_bank_v1':{'active':'Camera','cameras':[{'name':'Camera','settings':defaultSceneRender()},{'name':'Camera.001','settings':other}]}}};
    final rows=folderSceneCameras(root);expect(rows.length,2);expect(rows[0]['active'],isTrue);expect(rows[0]['settings']['location'],[1.0,2.0,3.0]);expect(rows[1]['active'],isFalse);expect(rows[1]['settings']['location'],[5.0,6.0,7.0]);
    expect(folderSceneCameras(null).single['name'],'Camera');
  });
  testWidgets('empty scene has guides, keyboard add and camera without a centered creation button',(tester)async{
    int additions=0,cameras=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:EmptySceneViewport(settings:defaultSceneRender(),onAdd:(_)=>additions++,onCamera:()=>cameras++))));
    await tester.pumpAndSettle();expect(find.byType(ModelingAxisGizmo),findsOneWidget);expect(find.text('新規シーンに立方体を追加'),findsNothing);
    await tester.tapAt(const Offset(240,180));await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);await tester.sendKeyEvent(LogicalKeyboardKey.keyA);await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);expect(additions,1);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpad0);expect(cameras,1);expect(tester.takeException(),isNull);
  });
}
