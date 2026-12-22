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
 for(final scenario in ['chapters-only','chapters-and-captions','duplicate-titles','wrong-destination','changed-title','chapter-off','native-rejected','async-busy']){
   testWidgets('AI edit multi-source chapters: $scenario',(t)async{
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
     final chapterReads=<List<Object?>>[],chapterWrites=<List<Object?>>[];

     final transport=ProjectTransport(readState:()=>state,canPlay:()=>false,seekCore:(_){},
       changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
     final cues=<String,List<Json>>{
       'a':[{'id':'qa','start':500,'duration':1600,'text':'音声の原文'}],
       'b':[{'id':'qa','start':4500,'duration':2500,'text':'映像の原文'}],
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
     Json chapterPlan(List<Json> ordered,List<Json> titles,SubtitleStyle827? style){
       final digest=makePlan(ordered),clips=digest['clips'] as List<Json>;
       return {'digest':digest,'captions':style==null?null:captionPlan(ordered,style),'chapters':[
         for(final (i,clip) in clips.indexed){
           'id':clip['id'],'cue_id':clip['cue_id'],
           'tick':(clip['start'] as int)+(scenario=='wrong-destination'&&i==0?100:0),
           'title':titles[i]['title'],
         },
       ]};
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
         previewMultiDigestChapters922:(items,titles,style){chapterReads.add([items,titles,style]);return chapterPlan(items,titles,style);},
         applyMultiDigestChapters922:(items,titles,plan,rev,tick,style)async{
           chapterWrites.add([items,titles,plan,rev,tick,style]);
           if(scenario=='native-rejected')throw StateError('chapter conflict after review');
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
     final captions=k('multi-digest-921-captions'),chapters=k('multi-digest-922-chapters'),
       titleA=find.byKey(const ValueKey(('multi-digest-922-title','a','qa'))),titleB=find.byKey(const ValueKey(('multi-digest-922-title','b','qa')));
     expect(t.widget<SwitchListTile>(captions).value,false);
     expect(t.widget<SwitchListTile>(chapters).value,false);
     await press(k('multi-digest-920-cue-a-qa'));await press(k('multi-digest-920-cue-b-qa'));
     await press(chapters);
     expect(find.descendant(of:titleA,matching:find.text('音声の原文')),findsOneWidget);
     expect(find.descendant(of:titleB,matching:find.text('映像の原文')),findsOneWidget);
     await t.ensureVisible(titleA);await t.enterText(titleA,scenario=='duplicate-titles'?' CHAPTER ':'音声の章');await t.pumpAndSettle();
     await t.ensureVisible(titleB);await t.enterText(titleB,scenario=='duplicate-titles'?'chapter':'映像の章');await t.pumpAndSettle();
     await press(k('multi-digest-920-up-1'));
     if(scenario=='duplicate-titles'){
       expect(t.widget<TextButton>(review).onPressed,isNull);
       expect(find.textContaining('重複しない名前'),findsOneWidget);
       expect(chapterReads,isEmpty);expect(chapterWrites,isEmpty);return;
     }
     final style=scenario=='chapters-and-captions'?SubtitleStyle827.white:null;
     if(style!=null)await press(captions);
     const expected=<Json>[{'id':'b','cue_id':'qa'},{'id':'a','cue_id':'qa'}];
     const titles=<Json>[{'id':'b','cue_id':'qa','title':'映像の章'},{'id':'a','cue_id':'qa','title':'音声の章'}];
     await press(review);
     expect(chapterReads.single,[expected,titles,style]);
     expect(previewCalls,isEmpty);expect(captionReads,isEmpty);
     expect(chapterWrites,isEmpty);expect(captionWrites,isEmpty);expect(applyCalls,isEmpty);
     if(scenario=='wrong-destination'){
       expect(apply,findsNothing);expect(find.textContaining('一致しません'),findsOneWidget);return;
     }
     expect(t.widget<Text>(k('multi-digest-922-chapter-0')).data,'00:00:13.000：映像の章（映像B）');
     expect(t.widget<Text>(k('multi-digest-922-chapter-1')).data,'00:00:15.500：音声の章（音声A）');
     expect(k('multi-digest-921-count'),style==null?findsNothing:findsOneWidget);
     if(scenario=='changed-title'){
       await t.ensureVisible(titleB);await t.enterText(titleB,'別の名前');await t.pumpAndSettle();
       expect(apply,findsNothing);expect(chapterWrites,isEmpty);
     }else if(scenario=='chapter-off'){
       await press(chapters);expect(apply,findsNothing);await press(review);await press(apply);
       expect(previewCalls.single,expected);expect(applyCalls,hasLength(1));expect(chapterWrites,isEmpty);
     }else{
       await press(apply);
       expect(chapterWrites.single,[expected,titles,chapterPlan(expected,titles,style),31,2100,style]);
       expect(applyCalls,isEmpty);expect(captionWrites,isEmpty);
       if(scenario=='async-busy'){
         expect(t.widget<FilledButton>(apply).onPressed,isNull);
         expect(t.widget<SwitchListTile>(chapters).onChanged,isNull);
         completion.complete();await t.pumpAndSettle();
       }
       expect(apply,findsNothing);
       expect(find.textContaining(scenario=='native-rejected'?'chapter conflict after review':'チャプターマーカーを追加しました'),findsOneWidget);
     }
     expect(t.takeException(),isNull);
   });
 }
}
