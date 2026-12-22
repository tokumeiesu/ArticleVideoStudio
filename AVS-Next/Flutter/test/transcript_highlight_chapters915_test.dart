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
  test('saved quote seeds one line of at most 32 Unicode scalars',(){
    expect(suggestedChapterTitle915('  あ\nい\tう '),'あ い う');
    expect(suggestedChapterTitle915('😀'*35).runes.length,32);
    expect(validChapterTitle915('あ\nい'),false);
    expect(validChapterTitle915('a'*121),false);
    expect(validChapterTitle915(' 独立した章 '),true);
  });
  for(final scenario in ['plain','intro','captions','collision','changed-title','stale-tick','disabled','empty']){
    testWidgets('AI highlight optional chapters: $scenario',(t)async{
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
      Json? bundle;
      final checks=<List<Object>>[],chapterApprovals=<List<Object>>[];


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
          checkDigestChapters915:(titles,plan){checks.add([titles,plan]);
            if(scenario=='collision')throw StateError('existing marker collision');
          },
          applyDigestNarrationChapters915:(plan,titles)async{chapterApprovals.add([plan,titles]);},
          applyHighlightCaptionBatchChapters915:(id,cues,plan,rev,tick,style,titles)async{
            chapterApprovals.add([id,cues,plan,rev,tick,style,titles]);
          },
          prepareDigestNarration913:(id,cues,captions,style,script,voice,rev,tick)async{
            prepared.add([id,cues,captions,style,script,voice.voice.id,rev,tick]);
            if(scenario=='during-prepare'){
              refresh((){state={...state,'tick':2300};session.dispatch({'op':'state'});});
            }
            final shift=scenario=='wrong-gap'?1251:1250;
            return bundle={'key':'fixture-prepared','preview':{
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
      final batch=k('highlights-911-batch'), review=k('highlights-911-review'), commit=k('highlights-911-apply');
      Future<void> press(Finder f)async {
        await t.ensureVisible(f);await t.tap(f);await t.pumpAndSettle();
      }
      await press(find.descendant(of:batch,matching:find.text('複数の見どころをまとめる')));
      final option=k('highlights-915-chapters'),titleA=k('highlights-915-title-cue-a'),
        titleB=k('highlights-915-title-cue-b');
      expect(t.widget<SwitchListTile>(option).value,false);
      expect(titleA,findsNothing);
      await press(k('highlights-911-choose-1'));
      await press(k('highlights-911-choose-0'));
      if(scenario!='disabled'){
        await press(option);
        await t.ensureVisible(titleA);await t.enterText(titleA,scenario=='empty'?'':'第一章');await t.pumpAndSettle();
        await t.ensureVisible(titleB);await t.enterText(titleB,'第二章');await t.pumpAndSettle();
      }
      await press(k('highlights-911-up-1'));
      if(scenario=='empty'){
        expect(t.widget<TextButton>(review).onPressed,isNull);
        expect(checks,isEmpty);expect(writes,isEmpty);return;
      }
      if(scenario=='captions'||scenario=='intro')await press(k('highlights-912-caption-option'));
      if(scenario=='intro'){
        final opening=k('highlights-913-opening-option'),script=k('highlights-913-opening-script'),
          voice=k('highlights-913-opening-voice');
        await press(opening);await t.ensureVisible(script);await t.enterText(script,'イントロ。');await t.pumpAndSettle();
        t.widget<DropdownButton<int>>(voice).onChanged!(0);await t.pumpAndSettle();
        await press(k('highlights-913-opening-prepare'));
      }else{
        await press(review);
      }
      expect(writes,isEmpty);expect(chapterApprovals,isEmpty);
      final expected=<Json>[{'cue_id':'cue-b','title':'第二章'},{'cue_id':'cue-a','title':'第一章'}];
      if(scenario=='collision'){
        expect(commit,findsNothing);expect(find.textContaining('existing marker collision'),findsOneWidget);
        expect(checks.single.first,expected);return;
      }
      if(scenario=='disabled'){
        expect(checks,isEmpty);await press(commit);
        expect(writes.single.containsKey('chapter_titles'),false);return;
      }
      expect(checks.single.first,expected);
      expect(t.widget<Text>(k('highlights-915-review-0')).data,
        scenario=='intro'?'8.450 秒：第二章':'7.200 秒：第二章');
      expect(t.widget<Text>(k('highlights-915-review-1')).data,
        scenario=='intro'?'10.950 秒：第一章':'9.700 秒：第一章');
      if(scenario=='changed-title'){
        await t.ensureVisible(titleA);await t.enterText(titleA,'変更済み');await t.pumpAndSettle();
        expect(commit,findsNothing);
      }else if(scenario=='stale-tick'){
        await press(seek);expect(t.widget<FilledButton>(commit).onPressed,isNull);
      }else{
        await press(commit);
        if(scenario=='intro'||scenario=='captions'){
          expect(chapterApprovals.single.last,expected);expect(writes,isEmpty);
          if(scenario=='intro')expect(chapterApprovals.single.first,same(bundle));
        }else{
          expect(writes.single['chapter_titles'],expected);expect(chapterApprovals,isEmpty);
        }
      }
      expect(speech.turns.single,same(original));
      expect(t.takeException(),isNull);
    });
  }
}
