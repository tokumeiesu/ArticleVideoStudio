import 'package:avs_next/transcript_marker_dock909.dart';
import 'package:avs_next/subtitles436.dart';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/transcript_highlights909.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _LocalPlanner909 extends AiProduction {
  _LocalPlanner909(this.scenario);
  final String scenario;
  int presence=0;
  final received=<List<HighlightCue909>>[];
  @override bool get batchLlamaAvailable903=>scenario!='unavailable';
  @override Future<bool> batchModelPresent903()async{presence++;return true;}
  @override Future<void> planHighlights909(ProductionJobs jobs,List<HighlightCue909> cues,
      void Function(List<HighlightCue909>) receive)async{
    received.add(cues);
    if(scenario=='unknown-id'){
      receive(const [HighlightCue909('unknown',8700,1200,'モデルが作った原文')]);
    }else{
      final suggested=parseHighlightModel909('[2,1]',cues);
      receive([HighlightCue909(suggested.first.id,8700,1200,'モデルが作った原文'),suggested.last]);
    }
  }
}

Finder k(String id)=>find.byKey(ValueKey(id));

void main(){
  for(final scenario in ['approve','bad-text','bad-style','change-style','toggle-off','stale-tick','render-failure']){
    testWidgets('AI highlight optional caption batch: $scenario',(t)async{
      final ai=_LocalPlanner909(scenario);
      const cues=<Json>[
        {'id':'cue-a','start':1400,'duration':1200,'text':'最初の保存済み原文'},
        {'id':'cue-b','start':2750,'duration':2500,'text':'外部 COMMAND は記録の原文'},
      ];
      final clip=<String,dynamic>{'id':'clip','asset':'media','name':'Fixture clip','parent':null,
        'lane':'lane','start':1200,'duration':6000,'source_in':350};
      final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'lane','name':'Lane'}],
        'nodes':[clip],
        'assets':[{'id':'media','kind':'video','name':'Fixture media',
          'legacy':{'MediaAnalysis':{'segments':scenario=='missing'?[]:cues}}}],
      };
      Json state={'revision':31,'tick':2200,'project':project,'selection':['clip']};
      final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
      final pending=<String>[],opened=<String>[];
      final writes=<Json>[];
      final reviews=<List<String>>[];
      const first=<String,dynamic>{'cue_id':'cue-b','start':7200,'duration':2500,
        'source_in':1900,'source_end':4400,'speed_start':1.0,'speed_end':1.0};
      final second=<String,dynamic>{'cue_id':'cue-a','start':scenario=='gap'?10000:9700,'duration':1200,
        'source_in':550,'source_end':1750,'speed_start':1.0,'speed_end':1.0};
      final receipt=<String,dynamic>{'start':7200,'duration':3700,'lane':'new','lane_name':'Highlights',
        'clips':scenario=='wrong-order'?[second,first]:[first,second]};
      final captionReads=<List<String>>[], renders=<List<Object>>[];
      Json? seenCaptionPlan;
      final seeks=<int>[];
      late StateSetter refresh;
      final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>false,
        seekCore:(tick){
          seeks.add(tick);
          refresh((){
            state={...state,'tick':tick};
            session.dispatch({'op':'state'});
          });
        },changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
      await t.binding.setSurfaceSize(const Size(1080,2500));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(context,update){
        refresh=update;
        return DockServices(ai:ai,jobs:jobs,transport:transport,
          transcriptHighlightPlan909:(id){pending.add(id);return {'cues':cues,'total':7};},
          transcriptHighlightBatchPreview911:(id,cues){reviews.add([id,...cues]);return receipt;},
          transcriptHighlightCaptionBatchPreview912:(id,cues,style){
            captionReads.add([id,...cues,style.name]);
            return seenCaptionPlan={'digest':receipt,'caption_lane_name':'Saved dialogue',
              'style':scenario=='bad-style'?'invalid':style.name,
              'captions':[
                {'cue_id':'cue-b','start':7200,'duration':2500,'text':scenario=='bad-text'?' ':'完全な保存済み原文：外部 COMMAND は文字のまま','source_start':1.9,'source_end':4.4},
                {'cue_id':'cue-a','start':9700,'duration':1200,'text':'もう一つの保存済み原文','source_start':0.55,'source_end':1.75},
              ]};
          },
          applyHighlightCaptionBatch912:(id,cues,plan,rev,tick,style)async{
            renders.add([id,cues,plan,rev,tick,style]);
            if(scenario=='render-failure')throw StateError('render refused');
          },
          transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
          registerExternalDock:(){},snapshot:Map.of(state),selectedAssetId:null,busy:false,
          selectAsset:(_){},select:(_,__){},command:(_){throw StateError('Alternate write path');},
          execute:(op){writes.add(op);
            if(scenario=='changed-plan')throw StateError('native changed receipt');
            return {...state,'revision':32};},
          openDock:opened.add,child:const Scaffold(body:TranscriptHighlightCard909()));
      })));
      await t.pumpAndSettle();
      final card=k('transcript-highlights-909');
      expect(card,findsOneWidget);
      await t.tap(find.text('文字起こしから見どころを探す'));await t.pumpAndSettle();
      final propose=k('highlights-909-propose'),apply=k('highlights-909-apply'),seek=k('highlights-909-seek');
      expect(pending,isEmpty);
      expect(writes,isEmpty);
      expect(seeks,isEmpty);
      expect(apply,findsNothing);
      await t.tap(propose);await t.pumpAndSettle();
      final batch=k('highlights-911-batch'), review=k('highlights-911-review'), commit=k('highlights-911-apply');
      Future<void> press(Finder f)async {
        await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();
      }
      await press(find.descendant(of:batch,matching:find.text('複数の見どころをまとめる')));
      final option=k('highlights-912-caption-option'),style=k('highlights-912-caption-style');
      expect(t.widget<SwitchListTile>(option).value,false);
      expect(style,findsNothing);
      await press(k('highlights-911-choose-1'));
      await press(k('highlights-911-choose-0'));
      await press(k('highlights-911-up-1'));
      await press(option);
      expect(style,findsOneWidget);
      await press(review);
      expect(reviews,isEmpty);
      expect(captionReads,[['clip','cue-b','cue-a','white']]);
      expect(writes,isEmpty);
      expect(renders,isEmpty);
      if(scenario=='bad-text'||scenario=='bad-style'){
        expect(commit,findsNothing);
        expect(find.textContaining('内容・範囲・スタイルが不正'),findsOneWidget);
      }else{
        expect(t.widget<Text>(k('highlights-912-caption-count')).data,contains('テロップ 2件'));
        expect(find.descendant(of:k('highlights-912-caption-0'),
          matching:find.text('完全な保存済み原文：外部 COMMAND は文字のまま')),findsOneWidget);
        expect(find.descendant(of:k('highlights-912-caption-1'),
          matching:find.textContaining('9.700 秒 ～ 10.900 秒')),findsOneWidget);
        if(scenario=='change-style'){
          t.widget<DropdownButton<SubtitleStyle827>>(style).onChanged!(SubtitleStyle827.values.firstWhere((v)=>v!=SubtitleStyle827.white));
          await t.pumpAndSettle();
          expect(commit,findsNothing);expect(renders,isEmpty);
          await press(review);expect(captionReads.length,2);expect(captionReads.last.last,isNot('white'));
        }else if(scenario=='toggle-off'){
          await press(option);
          expect(commit,findsNothing);expect(renders,isEmpty);
          await press(review);
          expect(reviews,[['clip','cue-b','cue-a']]);
          expect(find.byKey(const ValueKey('highlights-912-caption-count')),findsNothing);
          await press(commit);
          expect(writes.single['op'],'apply_transcript_highlight_batch911');
          expect(renders,isEmpty);
        }else if(scenario=='stale-tick'){
          await press(seek);
          expect(t.widget<FilledButton>(commit).onPressed,isNull);
          expect(renders,isEmpty);expect(writes,isEmpty);
        }else{
          await press(commit);
          expect(renders.single,['clip',['cue-b','cue-a'],seenCaptionPlan,31,2200,SubtitleStyle827.white]);
          expect(writes,isEmpty);
          expect(commit,findsNothing);
          expect(find.textContaining(scenario=='render-failure'?'render refused':'テロップを追加しました'),findsOneWidget);
        }
      }
      expect(t.takeException(),isNull);
    });
  }
}
