import 'package:avs_next/scene_rigid_kinematic889.dart';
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

Json body(String id,String shape,{bool passive=false,bool animated=false,List<double> half=const [.25,.25,.25]})=> {
  'id':id,'asset':'mesh','name':id,'start':0,'source_in':240,'duration':2500,'parent':'scene','lane':'l',
  'legacy':{'scene_pose_v1':{'location':id=='pusher'?[-1.6,0.0,.25]:id=='floor'?[0.0,0.0,-.10]:[0.0,0.0,.25]},
    'rigid_body_settings881':{'body_type':passive?'passive':'active','shape':shape,'mass':1,'restitution':0,
      'friction':0,'half_extents':half,'velocity':[0,0,0],if(animated)'kinematic':true}}
};
Json fixture(Json ball,Json pusher,Json floor)=>{'tick_rate':1000,'lanes':[{'id':'l'}],
  'nodes':[{'id':'scene','asset':null,'folder_kind':'scene','start':0,'duration':3000,'parent':null,'lane':'l'},ball,pusher,floor],
  'assets':[{'id':'mesh','kind':'model3d','path':'fixture.avsm','legacy':{'mesh_profile':true}}]};
List<Json> keys(num lo,num hi,{String ease='linear'})=>[
  {'tick':1140,'value':lo,'ease':ease},{'tick':2140,'value':hi,'ease':'linear'}
];

void main(){
  test('sampling uses source trim and rejects discontinuous moves or changing scale',(){
    final p=body('pusher','box',passive:true,animated:true),a=body('ball','sphere'),floor=body('floor','box',passive:true);
    p['legacy']['scene_curves851']={'location_x':keys(-1.6,.6),'location_y':keys(0,1)};
    final project=fixture(a,p,floor);
    final track=sceneKeyTrack846(project,'pusher')!;
    final s=sampleRigidKinematic889(track,400,2200,1000);
    final mid=s.firstWhere((s)=>(s.timeSeconds-1).abs()<1e-9);
    expect(s.first.position,[-1.6,.25,0.0]);
    expect(mid.position[0],closeTo(-.5,1e-9));
    expect(mid.position[2],closeTo(-.5,1e-9));
    expect(s.last.position,[.6,.25,-1.0]);
    p['legacy']['scene_curves851']={'location_x':keys(-1.6,.6,ease:'step')};
    expect(()=>sampleRigidKinematic889(track,400,2200,1000),throwsFormatException);
    p['legacy']['scene_curves851']={'scale_x':keys(1,2)};
    expect(()=>sampleRigidKinematic889(track,400,2200,1000),throwsFormatException);
  });
  for(final driven in [false,true]){
    testWidgets('Physics preview pushes sphere only for Animated Box = $driven',(t)async{
      final ball=body('ball','sphere');
      final pusher=body('pusher','box',passive:true,animated:driven,half:const [.3,.6,.25]);
      if(driven)pusher['legacy']['scene_curves851']={'location_x':keys(-1.6,.6)};
      final floor=body('floor','box',passive:true,half:const [5,5,.1]);
      final project=fixture(ball,pusher,floor);
      final state=<String,dynamic>{'project':project,'tick':400,'revision':4,'selection':['ball'],'preview':[{'id':'ball'}]};
      final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
      expect(session.focus.setFolder('scene','scene'),isTrue);
      final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>true,
        seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
      final calls=<Json>[];
      await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:state,
        transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
        registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},
        execute:(_)=>state,command:calls.add,select:(_,__){},child:Scaffold(body:SceneRigidBakePanel872(
        folder:'scene',node:ball,track:sceneKeyTrack846(project,'ball')!,
        pose:{'location':[0.0,0.0,.25]},enabled:true,models:[pusher,floor])))));
      await t.tap(find.byType(ExpansionTile).first);await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('rigid-interactions881')));await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('rigid-889-animated-count')),driven?findsOneWidget:findsNothing);
      final mode=find.descendant(of:find.byKey(const ValueKey('rigid-world-output882')),matching:find.text('プレビュー'));
      await t.tap(mode);await t.pumpAndSettle();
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
      expect(edits.single['id'],'ball');
      final x=(edits.single['curves']['location_x'] as List).cast<Map>();
      expect(x.first['tick'],640);
      expect(x.last['value'],driven?greaterThan(1):closeTo(0,1e-9));
      await t.pumpWidget(const SizedBox.shrink());session.close();jobs.close();transport.close();
    });
  }
}
