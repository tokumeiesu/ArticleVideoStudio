import 'dart:async';
import 'package:avs_next/multi_digest_dock920.dart';
import 'package:avs_next/subtitles436.dart';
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
 for(final scenario in ['captions','style-stale','option-off','wrong-source','native-rejected','async-busy','unavailable']){
   testWidgets('AI edit multi-source captions: $scenario',(t)async{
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
     final captionReads=<List<Object>>[],captionWrites=<List<Object>>[];
     final completion=Completer<void>();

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
     Json captionPlan(List<Json> ordered,SubtitleStyle827 style){
       final digest=makePlan(ordered),clips=digest['clips'] as List<Json>;
       return {'digest':digest,'caption_lane_name':'Caption lane','style':style.name,
         'captions':[for(final (i,clip) in clips.indexed){
           'id':scenario=='wrong-source'&&i==0?'unknown':clip['id'],'cue_id':clip['cue_id'],
           'start':clip['start'],'duration':clip['duration'],'text':'保存済み原文全体 ${clip["id"]}',
           'source_start':0.80,'source_end':3.1,
         }]};
     }
     await t.binding.setSurfaceSize(const Size(1080,2400));
     addTearDown(()=>t.binding.setSurfaceSize(null));
     await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(context,update){

       return DockServices(ai:ai,jobs:jobs,transport:transport,
         planMultiDigestCues920:(ids){
           loadCalls.add(ids);
           return {'sources':[for(final id in ids){'id':id,'name':labels[id],'total':1,'cues':cues[id]}]};
         },
         previewMultiDigest920:(items){previewCalls.add(items);return makePlan(items);},
         previewMultiDigestCaptions921:(items,style){
           captionReads.add([items,style]);
           if(scenario=='unavailable')throw StateError('no matching transcript source');
           return captionPlan(items,style);
         },
         applyMultiDigestCaptions921:(items,plan,rev,tick,style)async{
           captionWrites.add([items,plan,rev,tick,style]);
           if(scenario=='native-rejected')throw StateError('source changed during render');
           if(scenario=='async-busy')await completion.future;
         },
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
     final captions=k('multi-digest-921-captions'),style=k('multi-digest-921-style');
     expect(t.widget<SwitchListTile>(captions).value,false);
     await press(k('multi-digest-920-cue-a-qa'));await press(k('multi-digest-920-cue-b-qb'));
     await press(k('multi-digest-920-up-1'));await press(captions);
     const expected=<Json>[{'id':'b','cue_id':'qb'},{'id':'a','cue_id':'qa'}];
     await press(review);
     expect(previewCalls,isEmpty);expect(captionReads.single,[expected,SubtitleStyle827.white]);
     expect(captionWrites,isEmpty);expect(applyCalls,isEmpty);
     if(scenario=='wrong-source'||scenario=='unavailable'){
       expect(apply,findsNothing);
       expect(find.textContaining(scenario=='wrong-source'?'一致しません':'no matching transcript source'),findsOneWidget);
       return;
     }
     expect(find.textContaining('テロップ 2件'),findsOneWidget);
     expect(find.descendant(of:k('multi-digest-921-row-0'),matching:find.text('保存済み原文全体 b')),findsOneWidget);
     expect(find.descendant(of:k('multi-digest-921-row-1'),
        matching:find.textContaining('00:00:15.500 ～ 00:00:17.100')),findsOneWidget);
     if(scenario=='style-stale'){
       t.widget<DropdownButton<SubtitleStyle827>>(style).onChanged!(SubtitleStyle827.amber);
       await t.pumpAndSettle();expect(apply,findsNothing);
       await press(review);expect(captionReads.last,[expected,SubtitleStyle827.amber]);
       expect(captionWrites,isEmpty);
     }else if(scenario=='option-off'){
       await press(captions);expect(apply,findsNothing);
       await press(review);await press(apply);
       expect(previewCalls.single,expected);expect(applyCalls,hasLength(1));expect(captionWrites,isEmpty);
     }else{
       await press(apply);
       expect(captionWrites.single,[expected,captionPlan(expected,SubtitleStyle827.white),31,2100,SubtitleStyle827.white]);
       expect(applyCalls,isEmpty);
       if(scenario=='async-busy'){
         expect(t.widget<FilledButton>(apply).onPressed,isNull);
         expect(t.widget<SwitchListTile>(captions).onChanged,isNull);
         completion.complete();await t.pumpAndSettle();
       }
       expect(apply,findsNothing);
       expect(find.textContaining(scenario=='native-rejected'?'source changed during render':'テロップを新規レーンに追加しました'),findsOneWidget);
     }
     expect(t.takeException(),isNull);
   });
 }
}
