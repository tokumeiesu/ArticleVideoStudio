import 'package:avs_next/transcript_marker_dock909.dart';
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
  for(final scenario in ['approve','gap','wrong-order','stale-tick','changed-plan','picks-other']){
    testWidgets('AI highlight batch receipt: $scenario',(t)async{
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
      await t.binding.setSurfaceSize(const Size(1080,2100));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(context,update){
        refresh=update;
        return DockServices(ai:ai,jobs:jobs,transport:transport,
          transcriptHighlightPlan909:(id){pending.add(id);return {'cues':cues,'total':7};},
          transcriptHighlightBatchPreview911:(id,cues){reviews.add([id,...cues]);return receipt;},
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
      expect(t.widget<TextButton>(review).onPressed,isNull);
      expect(find.textContaining('速度カーブ・フェード・音響効果付き'),findsOneWidget);
      await press(k('highlights-911-choose-1'));
      expect(t.widget<TextButton>(review).onPressed,isNull);
      await press(k('highlights-911-choose-0'));
      await press(k('highlights-911-up-1'));
      expect(reviews,isEmpty);
      expect(commit,findsNothing);
      await press(review);
      expect(reviews,[['clip','cue-b','cue-a']]);
      expect(writes,isEmpty);
      expect(seeks,isEmpty);
      if(scenario=='gap'||scenario=='wrong-order'){
        expect(commit,findsNothing);
        expect(find.textContaining('安全に確認できません'),findsOneWidget);
      }else{
        expect(t.widget<Text>(k('highlights-911-total')).data,contains('7.200 秒 ／ 合計 3.700 秒'));
        final row=k('highlights-911-target-0');
        expect(find.descendant(of:row,matching:find.textContaining('追加先：7.200 秒 ～ 9.700 秒')),findsOneWidget);
        expect(find.descendant(of:row,matching:find.textContaining('元の素材内：1.900 秒 ～ 4.400 秒')),findsOneWidget);
        final row1=k('highlights-911-target-1');
        expect(find.descendant(of:row1,matching:find.textContaining('追加先：9.700 秒 ～ 10.900 秒')),findsOneWidget);
        if(scenario=='picks-other'){
          await press(k('highlights-911-choose-1'));
          expect(commit,findsNothing);expect(writes,isEmpty);
        }else if(scenario=='stale-tick'){
          await press(seek);
          expect(seeks,[2750]);expect(t.widget<FilledButton>(commit).onPressed,isNull);
          expect(t.widget<FilledButton>(apply).onPressed,isNotNull);
          expect(writes,isEmpty);
        }else{
          await press(commit);
          expect(writes.single,{'op':'apply_transcript_highlight_batch911',
            'id':'clip','cue_ids':['cue-b','cue-a'],'expected_plan':receipt,'expected_revision':31,'expected_tick':2200});
          expect(commit,findsNothing);
          expect(find.textContaining(scenario=='changed-plan'?'再確認してください':'Undoで一括で戻せます'),findsOneWidget);
        }
      }
      expect(t.takeException(),isNull);
    });
  }
}
