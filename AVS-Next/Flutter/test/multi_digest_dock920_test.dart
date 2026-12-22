import 'package:avs_next/multi_digest_dock920.dart';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder k(String id)=>find.byKey(ValueKey(id));
void main(){
 for(final scenario in ['approve','all-three','invalid-plan','stale','reorder','apply-rejected','single','unsupported']){
   testWidgets('AI edit multi-source digest: $scenario',(t)async{
     final labels={'a':'音声A','b':'映像B','c':'音声C'};
     final rows=<Json>[
       for(final (i,id) in labels.keys.indexed) {
         'id':id,'asset':'asset-$id','name':labels[id],'parent':null,
         'lane':'lane','start':i*4000,'duration':4000,'source_in':300,
       },
     ];
     final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'lane','name':'Lane'}],
       'nodes':rows,'assets':[for(final id in labels.keys){
         'id':'asset-$id','kind':id=='a'?'audio':id=='b'&&scenario=='unsupported'?'image':'video',
         'name':labels[id]}]};
     final selection=scenario=='single'?['a']:scenario=='all-three'?['a','b','c']:['a','b'];
     Json state={'revision':31,'tick':2100,'project':project,'selection':selection};
     final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
     final ai=AiProduction(),jobs=ProductionJobs();
     final loadCalls=<List<String>>[],previewCalls=<List<Json>>[],applyCalls=<Json>[];
     late StateSetter refresh;
     final transport=ProjectTransport(readState:()=>state,canPlay:()=>false,seekCore:(_){},
       changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
     final cues=<String,List<Json>>{
       'a':[{'id':'qa','start':500,'duration':1600,'text':'音声の原文'}],
       'b':[{'id':'qb','start':4500,'duration':2500,'text':'映像の原文'}],
       'c':[{'id':'qc','start':8500,'duration':1200,'text':'別素材の原文'}],
     };
     Json makePlan(List<Json> ordered){
       final clips=<Json>[];var start=13000;
       for(final item in ordered){
         final id=item['id'] as String,cue=cues[id]!.single,len=cue['duration'] as int;
         clips.add({'id':id,'cue_id':cue['id'],'start':start,'duration':len,
           'source_in':800,'source_end':800+len,'speed_start':1.0,'speed_end':1.0});
         start+=len;
       }
       return {'start':13000,'duration':start-13000,'end':start,'lane':'new','lane_name':'Digest',
         'clips':scenario=='invalid-plan'?clips.reversed.toList():clips};
     }
     await t.binding.setSurfaceSize(const Size(1080,2400));
     addTearDown(()=>t.binding.setSurfaceSize(null));
     await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(context,update){
       refresh=update;
       return DockServices(ai:ai,jobs:jobs,transport:transport,
         planMultiDigestCues920:(ids){
           loadCalls.add(ids);
           return {'sources':[for(final id in ids){'id':id,'name':labels[id],'total':1,'cues':cues[id]}]};
         },
         previewMultiDigest920:(items){previewCalls.add(items);return makePlan(items);},
         applyMultiDigest920:(items,plan,rev,tick){
           applyCalls.add({'items':items,'expected_plan':plan,'expected_revision':rev,'expected_tick':tick});
           if(scenario=='apply-rejected')throw StateError('Placement changed');
           return state;
         },
         transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
         registerExternalDock:(){},snapshot:Map.of(state),selectedAssetId:null,busy:false,
         selectAsset:(_){},select:(_,__){},command:(_){throw StateError('Unexpected command');},
         execute:(_){throw StateError('Unexpected alternate write path');},child:const Scaffold(body:MultiDigestCard920()));
     })));
     await t.pumpAndSettle();
     final card=k('multi-digest-920'),load=k('multi-digest-920-load'),review=k('multi-digest-920-review'),
       apply=k('multi-digest-920-apply');
     if(scenario=='single'||scenario=='unsupported'){expect(card,findsNothing);return;}
     Future<void> press(Finder f)async{
       await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();
     }
     await press(find.descendant(of:card,matching:find.text('複数の素材からダイジェスト')));
     expect(loadCalls,isEmpty);
     await press(load);expect(loadCalls,[selection]);
     expect(find.textContaining('元のタイムライン：00:00:00.500'),findsOneWidget);
     expect(t.widget<TextButton>(review).onPressed,isNull);
     await press(k('multi-digest-920-cue-a-qa'));
     await press(k('multi-digest-920-cue-b-qb'));
     if(scenario=='all-three'){
       expect(t.widget<TextButton>(review).onPressed,isNull);
       await press(k('multi-digest-920-cue-c-qc'));
     }
     await press(k('multi-digest-920-up-1'));
     expect(previewCalls,isEmpty);expect(applyCalls,isEmpty);
     await press(review);
     final expected=<Json>[{'id':'b','cue_id':'qb'},{'id':'a','cue_id':'qa'},
       if(scenario=='all-three'){'id':'c','cue_id':'qc'}];
     expect(previewCalls.single,expected);expect(applyCalls,isEmpty);
     if(scenario=='invalid-plan'){
       expect(apply,findsNothing);expect(find.textContaining('一致しません'),findsOneWidget);
       return;
     }
     expect(find.descendant(of:k('multi-digest-920-destination-0'),
       matching:find.textContaining('元の素材内：00:00:00.800 ～ 00:00:03.300 ／ 追加先：00:00:13.000 ～ 00:00:15.500')),findsOneWidget);
     expect(find.descendant(of:k('multi-digest-920-range'),matching:find.textContaining(
       scenario=='all-three'?'00:00:18.300':'00:00:17.100'),matchRoot:true),findsOneWidget);
     if(scenario=='stale'){
       refresh((){state={...state,'selection':['a']};session.dispatch({'op':'state'});});await t.pumpAndSettle();
       expect(card,findsNothing);
       refresh((){state={...state,'selection':selection};session.dispatch({'op':'state'});});await t.pumpAndSettle();
       if(apply.evaluate().isEmpty)await press(find.descendant(of:card,matching:find.text('複数の素材からダイジェスト')));
       expect(t.widget<FilledButton>(apply).onPressed,isNull);expect(applyCalls,isEmpty);
     }else if(scenario=='reorder'){
       await press(k('multi-digest-920-up-1'));expect(apply,findsNothing);expect(applyCalls,isEmpty);
     }else{
       await press(apply);
       expect(applyCalls.single,{'items':expected,'expected_plan':makePlan(expected),'expected_revision':31,'expected_tick':2100});
       expect(apply,findsNothing);
       expect(find.textContaining(scenario=='apply-rejected'?'Placement changed':'元の配置は変更していません'),findsOneWidget);
     }
     expect(t.takeException(),isNull);
   });
 }
}
