import 'dart:async';
import 'package:avs_next/transcript_marker_dock909.dart';
import 'package:avs_next/speech_production.dart';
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

class _PreparedSpeech extends SpeechProduction {
  SpeechVoice voice=const SpeechVoice('VOICEVOX',7,'Fixture speaker');
  @override List<SpeechVoice?> get cast=>[voice];
}


void main(){
  for(final scenario in ['approve','existing-manual','during-manual','order-roundtrip','stale-tick','stale-selection','invalid-response']){
    testWidgets('AI highlight opening AI draft: $scenario',(t)async{
      final ai=_LocalPlanner909(scenario), speech=_PreparedSpeech();
      speech.addTurn(0,text:'既存の読み上げ原稿');
      final original=speech.turns.single;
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
      final seeks=<int>[];
      final prepared=<List<Object>>[],applied=<Json>[],discarded=<Json>[];
      final draftCalls=<List<String>>[];
      final draftResponse=Completer<String>();

      late StateSetter refresh;
      final jobs=ProductionJobs(),transport=ProjectTransport(readState:()=>state,canPlay:()=>false,
        seekCore:(tick){
          seeks.add(tick);
          refresh((){
            state={...state,'tick':tick};
            session.dispatch({'op':'state'});
          });
        },changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
      await t.binding.setSurfaceSize(const Size(1080,3000));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(context,update){
        refresh=update;
        return DockServices(ai:ai,jobs:jobs,transport:transport,speech:speech,
          draftDigestNarration914:(ids){draftCalls.add(ids);return draftResponse.future;},
          prepareDigestNarration913:(id,cues,captions,style,script,voice,rev,tick)async{
            prepared.add([id,cues,captions,style,script,voice.voice.id,rev,tick]);
            if(scenario=='during-prepare'){
              refresh((){state={...state,'tick':2300};session.dispatch({'op':'state'});});
            }
            final shift=scenario=='wrong-gap'?1251:1250;
            return {'key':'fixture-prepared','preview':{
              'intro':{'start':7200,'duration':1250,'end':8450,'lane':'new','lane_name':'Intro',
                'text':script,'provider':'VOICEVOX','style_id':7,'source_sha256':'a'*64},
              'digest':{...receipt,'start':7200+shift,'clips':[
                for(final row in receipt['clips'] as List<Json>) {...row,'start':(row['start'] as int)+shift},
              ]},
              'captions':{'caption_lane_name':'Saved dialogue','style':style.name,'captions':[
                {'cue_id':'cue-b','start':8450,'duration':2500,'text':'保存済み原文1','source_start':1.9,'source_end':4.4},
                {'cue_id':'cue-a','start':10950,'duration':1200,'text':'保存済み原文2','source_start':0.55,'source_end':1.75},
              ]},
            }};
          },
          applyDigestNarration913:(plan)async{applied.add(plan);
            if(scenario=='apply-failure')throw StateError('native rejected');},
          discardDigestNarration913:(plan)async{discarded.add(plan);},
          transcriptHighlightPlan909:(id){pending.add(id);return {'cues':cues,'total':7};},
          transcriptHighlightBatchPreview911:(id,cues){reviews.add([id,...cues]);return receipt;},
          transcriptHighlightCaptionBatchPreview912:(id,cues,style){
            captionReads.add([id,...cues,style.name]);
            return {'digest':receipt,'caption_lane_name':'Saved dialogue',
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
      final batch=k('highlights-911-batch'), commit=k('highlights-911-apply');
      Future<void> press(Finder f)async {
        await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();
      }
      await press(find.descendant(of:batch,matching:find.text('複数の見どころをまとめる')));
      final opening=k('highlights-913-opening-option'),script=k('highlights-913-opening-script'),
        draft=k('highlights-914-opening-draft'), prep=k('highlights-913-opening-prepare');
      expect(t.widget<SwitchListTile>(opening).value,false);
      expect(draft,findsNothing);
      await press(k('highlights-911-choose-1'));
      await press(k('highlights-911-choose-0'));
      await press(k('highlights-911-up-1'));
      await press(opening);
      expect(t.widget<TextButton>(draft).onPressed,isNotNull);
      expect(t.widget<TextButton>(prep).onPressed,isNull);
      expect(draftCalls,isEmpty);
      if(scenario=='existing-manual'){
        await t.ensureVisible(script);
        await t.enterText(script,'手書き原稿');await t.pumpAndSettle();
        expect(t.widget<TextButton>(draft).onPressed,isNull);
        expect(draftCalls,isEmpty);
      }else{
        await press(draft);
        expect(t.widget<TextButton>(draft).onPressed,isNull);
        expect(draftCalls,[['cue-b','cue-a']]);
        if(scenario=='during-manual'){
          await t.ensureVisible(script);
          await t.enterText(script,'手書き原稿');await t.pumpAndSettle();
        }else if(scenario=='order-roundtrip'){
          await press(k('highlights-911-up-1'));
          await press(k('highlights-911-up-1'));
        }else if(scenario=='stale-tick'){
          await press(seek);
        }else if(scenario=='stale-selection'){
          refresh((){state={...state,'selection':<String>[]};session.dispatch({'op':'state'});});await t.pumpAndSettle();
        }
        draftResponse.complete(scenario=='invalid-response'?'あ'*241:'保存済み原文からの冒頭案。');
        await t.pumpAndSettle();
        if(scenario=='approve'){
          expect(t.widget<TextField>(script).controller!.text,'保存済み原文からの冒頭案。');
          expect(t.widget<TextButton>(draft).onPressed,isNull);
          expect(t.widget<TextButton>(prep).onPressed,isNull,reason:'voice still unselected');
        }else if(scenario=='during-manual'){
          expect(t.widget<TextField>(script).controller!.text,'手書き原稿');
        }else{
          expect(t.widget<TextField>(script).controller!.text,isEmpty);
        }
        expect(commit,findsNothing);
      }
      expect(prepared,isEmpty);expect(applied,isEmpty);expect(discarded,isEmpty);
      expect(writes,isEmpty);expect(renders,isEmpty);
      expect(speech.turns.single,same(original));
      expect(t.takeException(),isNull);
    });
  }
}
