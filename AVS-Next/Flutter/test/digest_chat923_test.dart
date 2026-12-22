import 'package:avs_next/ai_docks.dart';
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
 for(final scenario in ['draft-apply','wrong-destination','duplicate-titles','stale','cancel','native-rejected','unsupported']){
   testWidgets('AI edit digest from chat: $scenario',(t)async{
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
     final chapterReads=<List<Object?>>[],chapterWrites=<List<Object?>>[];
     late StateSetter refresh;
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
       refresh=update;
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
         },
         previewMultiDigestChapters922:(items,titles,style){chapterReads.add([items,titles,style]);return chapterPlan(items,titles,style);},
         applyMultiDigestChapters922:(items,titles,plan,rev,tick,style)async{
           chapterWrites.add([items,titles,plan,rev,tick,style]);
           if(scenario=='native-rejected')throw StateError('chapter conflict after review');
         },
         applyMultiDigest920:(items,plan,rev,tick){
           applyCalls.add({'items':items,'expected_plan':plan,'expected_revision':rev,'expected_tick':tick});
           if(scenario=='apply-rejected')throw StateError('Placement changed');
           return state;
         },
         transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
         registerExternalDock:(){},snapshot:Map.of(state),selectedAssetId:null,busy:false,
         selectAsset:(_){},select:(_,__){},command:(_){throw StateError('Unexpected command');},
         execute:(_){throw StateError('Unexpected alternate write path');},child:const Scaffold(body:AiEditDock()));
     })));
     await t.pumpAndSettle();
     expect(k('multi-digest-920'),findsNothing);
     expect(k('multi-digest-921-captions'),findsNothing);
     expect(k('multi-digest-922-chapters'),findsNothing);
     final field=find.byType(TextField);
     final submit=find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='送信');
     Future<void> say(String text) async {
       await t.enterText(field,text);await t.pump();
       expect(t.widget<IconButton>(submit).onPressed,isNotNull);
       await t.tap(submit);await t.pumpAndSettle();
     }
     if(scenario=='unsupported'){
       await say('複数素材からダイジェストを作って');
       expect(loadCalls,isEmpty);expect(chapterWrites,isEmpty);
       return;
     }
     await say('ダイジェスト候補');
     expect(loadCalls.length,1);
     await say('ダイジェスト候補：#2 #1、同期字幕付き、スタイル：ミント、チャプター付き\n章1：「映像編」\n章2：「'+(scenario=='duplicate-titles'?'映像編':'音声編')+'」');
     expect(k('multi-digest-920-apply'),findsNothing);
     expect(chapterWrites,isEmpty);
     if(scenario=='duplicate-titles'){expect(chapterReads,isEmpty);return;}
     expect(chapterReads.single[0],[{'id':'b','cue_id':'qa'},{'id':'a','cue_id':'qa'}]);
     expect(chapterReads.single[2],SubtitleStyle827.mint);
     if(scenario=='wrong-destination'){
       await say('ダイジェスト案を適用');
       expect(chapterWrites,isEmpty);return;
     }
     expect(find.text('ダイジェストの編集差分（未適用）'),findsOneWidget);
     if(scenario=='stale'){
       refresh((){state={...state,'revision':32};session.dispatch({'op':'state'});});
       await t.pumpAndSettle();
     }
     if(scenario=='cancel')await say('ダイジェスト案を破棄');
     await say('ダイジェスト案を適用');
     if(scenario=='stale'||scenario=='cancel'){expect(chapterWrites,isEmpty);return;}
     expect(chapterWrites.single[3],31);
     expect(chapterWrites.single[4],2100);
     if(scenario=='native-rejected')expect(find.textContaining('chapter conflict'),findsOneWidget);
     else expect(find.textContaining('Undoで一括'),findsOneWidget);
   });
 }
}
