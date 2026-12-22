import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/scene_rigid_properties883.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  testWidgets('Physics Add, legacy Active, Passive box validate, Save, reselect, Remove', (t) async {
    final a=<String,dynamic>{'id':'a','name':'Ball A','parent':'folder'};
    final b=<String,dynamic>{'id':'b','name':'Ball B','parent':'folder','legacy':{
      'scene_pose_v1':{'rotation':[0.0,0.0,35.0],'scale':[2.0,3.0,4.0]},
      'rigid_body_settings881':{'shape':'sphere','mass':2.0,'restitution':.4,
        'friction':.2,'half_extents':[.8,.8,.8],'velocity':[0.0,0.0,0.0]},
    }};
    final folder={'id':'folder','asset':null,'folder_kind':'scene','start':0,
      'duration':1800,'parent':null,'lane':'l'};
    final state=<String,dynamic>{'project':{'tick_rate':1000,'lanes':[{'id':'l'}],
      'nodes':[folder,a,b],'assets':[]},'selection':['a'],'tick':200,'revision':9};
    final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
    expect(session.focus.setFolder('scene','folder'),isTrue);
    final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>true,
      seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
    final commands=<Json>[];
    Json selected=a;
    void change(Json command){
      commands.add(command);
      final node=command['id']=='a'?a:b;
      final legacy=Map<String,dynamic>.from(node['legacy'] as Map? ?? const {});
      final settings=command['settings'];
      if(settings==null){legacy.remove('rigid_body_settings881');}
      else{legacy['rigid_body_settings881']=Map<String,dynamic>.from(settings as Map);}
      node['legacy']=legacy;
      state['revision']=(state['revision'] as int)+1;
    }
    Future<void> render() async {
      state['selection']=[selected['id']];
      await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,
        snapshot:Map.of(state),transfers:ProjectTransfer(session),focus:session.focus,
        changeFolderFocus:(_,__)=>false,registerExternalDock:(){},jobs:jobs,
        selectedAssetId:null,busy:false,selectAsset:(_){},execute:(_)=>state,
        command:change,select:(_,__){},child:Scaffold(body:SceneRigidProperties883(
          folder:'folder',node:selected,enabled:true)))));
      await t.pumpAndSettle();
    }
    Finder k(String key)=>find.byKey(ValueKey(key));
    Future<void> click(Finder f) async {
      await t.ensureVisible(f);await t.pumpAndSettle();await t.tap(f);await t.pumpAndSettle();
    }
    await render();await click(k('rigid-properties883'));
    await click(k('rigid-body-add883'));
    expect(commands.single,containsPair('op','set_scene_rigid_body883'));
    expect(commands.single['settings']['body_type'],'active');
    expect(commands.single['expected_revision'],9);
    expect(commands.single['settings']['angular_dynamics'],isFalse);
    await render();expect(find.text('アクティブ (Active)'),findsOneWidget);

    selected=b;await render();expect(find.text('アクティブ (Active)'),findsOneWidget);
    expect(commands.length,1); // reading old settings never silently rewrites them
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-role'));
    await click(find.text('パッシブ').last);
    expect(k('rigid-883-mass'),findsNothing);
    await click(k('rigid-883-shape'));
    await click(find.text('箱').last);
    expect(t.widget<Text>(k('rigid-box-dialog-orientation884')).data,contains('Z 35.0°'));
    expect(k('rigid-box-dimensions-help884'),findsOneWidget);
    expect(k('rigid-883-angular885'),findsNothing);
    expect(k('rigid-883-angular-passive885'),findsOneWidget);
    final y=k('rigid-883-half-1');
    await t.ensureVisible(y);await t.enterText(y,'0');await t.pumpAndSettle();
    await click(k('rigid-883-save'));
    expect(commands.length,1);
    expect(k('rigid-883-error'),findsOneWidget);
    await t.ensureVisible(y);await t.enterText(y,'1.25');await t.pumpAndSettle();
    await click(k('rigid-883-save'));
    expect(commands.last['id'],'b');
    expect(commands.last['settings']['body_type'],'passive');
    expect(commands.last['settings']['shape'],'box');
    expect(commands.last['settings']['half_extents'],[.8,1.25,.8]);
    expect(commands.last['settings']['velocity'],[0,0,0]);
    expect(commands.last['settings']['angular_dynamics'],isFalse);
    await render();expect(find.text('パッシブ (Passive)'),findsOneWidget);
    expect(t.widget<Text>(k('rigid-box-orientation884')).data,contains('Z 35.0°'));
    b['legacy']['scene_pose_v1']['rotation']=[-10.0,25.0,80.0];
    await render();
    expect(t.widget<Text>(k('rigid-box-orientation884')).data,contains('X -10.0°  Y 25.0°  Z 80.0°'));
    expect(b['legacy']['rigid_body_settings881']['half_extents'],[.8,1.25,.8]);
    expect(commands.length,2);
    selected=a;await render();expect(find.text('アクティブ (Active)'),findsOneWidget);
    selected=b;await render();expect(find.text('パッシブ (Passive)'),findsOneWidget);
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-role'));
    await click(find.text('アクティブ').last);
    final angular=k('rigid-883-angular885');
    expect(t.widget<SwitchListTile>(angular).value,isFalse);
    await click(angular);
    expect(t.widget<SwitchListTile>(angular).value,isTrue);
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['angular_dynamics'],isTrue);
    await render();expect(find.text('回転：衝突で変化'),findsOneWidget);
    selected=a;await render();expect(k('rigid-box-angular-summary885'),findsNothing);
    selected=b;await render();expect(find.text('回転：衝突で変化'),findsOneWidget);
    await click(k('rigid-body-edit883'));
    expect(t.widget<SwitchListTile>(angular).value,isTrue);
    await click(k('rigid-883-role'));
    await click(find.text('パッシブ').last);
    expect(angular,findsNothing);
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['angular_dynamics'],isFalse);
    await render();
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-shape'));
    await click(find.text('凸包 (Convex Hull)').last);
    expect(k('rigid-887-hull-help'),findsOneWidget);
    expect(k('rigid-883-half-0'),findsNothing);
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['shape'],'hull');
    expect(commands.last['settings']['body_type'],'passive');
    await render();
    expect(find.text('衝突形状：凸包 (Convex Hull)'),findsOneWidget);
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-role'));
    await click(find.text('アクティブ').last);
    await click(k('rigid-883-shape'));
    expect(find.text('凸包 (Convex Hull)').hitTestable(),findsNothing);
    await t.tapAt(const Offset(5,5));await t.pumpAndSettle();
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['shape'],'box');
    await render();
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-role'));
    await click(find.text('パッシブ').last);
    await click(k('rigid-883-shape'));
    await click(find.text('メッシュ (Mesh)').last);
    expect(k('rigid-888-mesh-help'),findsOneWidget);
    expect(k('rigid-883-half-0'),findsNothing);
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['shape'],'mesh');
    expect(commands.last['settings']['body_type'],'passive');
    await render();
    expect(find.text('衝突形状：メッシュ (Mesh)'),findsOneWidget);
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-role'));
    await click(find.text('アクティブ').last);
    await click(k('rigid-883-shape'));
    expect(find.text('メッシュ (Mesh)').hitTestable(),findsNothing);
    await t.tapAt(const Offset(5,5));await t.pumpAndSettle();
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['shape'],'box');
    await render();
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-role'));
    await click(find.text('パッシブ').last);
    final animated=k('rigid-889-animated');
    expect(t.widget<SwitchListTile>(animated).value,isFalse);
    await click(animated);
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['body_type'],'passive');
    expect(commands.last['settings']['kinematic'],isTrue);
    await render();
    expect(k('rigid-889-animated-summary'),findsOneWidget);
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-shape'));
    await click(find.text('メッシュ (Mesh)').last);
    expect(t.widget<SwitchListTile>(animated).value,isTrue);
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['shape'],'mesh');
    expect(commands.last['settings']['kinematic'],isTrue);
    await render();
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-role'));
    await click(find.text('パッシブ').last);
    await click(k('rigid-888-mesh-shape'));
    await click(find.text('凸包 (Convex Hull)').last);
    expect(k('rigid-889-animated'),findsOneWidget);
    expect(t.widget<SwitchListTile>(animated).value,isTrue);
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['shape'],'hull');
    expect(commands.last['settings']['kinematic'],isTrue);
    await render();
    expect(k('rigid-889-animated-summary'),findsOneWidget);
    await click(k('rigid-body-edit883'));
    await click(k('rigid-883-role'));
    await click(find.text('アクティブ').last);
    expect(animated,findsNothing);
    await click(k('rigid-883-save'));
    expect(commands.last['settings']['shape'],'box');
    expect(commands.last['settings'].containsKey('kinematic'),isFalse);
    await render();
    await click(k('rigid-body-remove883'));
    expect(commands.last['settings'],isNull);
    expect(a['legacy']['rigid_body_settings881'],isNotNull);
    await render();expect(k('rigid-body-add883'),findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
  });
}

