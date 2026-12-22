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
  for(final scenario in ['approve','unsafe','stale-tick','changed-plan','picks-other']){
    testWidgets('AI highlight extract receipt: $scenario',(t)async{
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
      final receipt=<String,dynamic>{'start':scenario=='unsafe'?0:7200,'duration':2500,
        'source_in':1900,'source_end':4400,'lane':'new','lane_name':'見どころ',
        'speed_start':1.0,'speed_end':1.0};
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
      await t.binding.setSurfaceSize(const Size(1080,1500));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(context,update){
        refresh=update;
        return DockServices(ai:ai,jobs:jobs,transport:transport,
          transcriptHighlightPlan909:(id){pending.add(id);return {'cues':cues,'total':7};},
          transcriptHighlightExtractPreview910:(id,cue){reviews.add([id,cue]);return receipt;},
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
      final review=k('highlights-910-extract-review'),extract=k('highlights-910-extract-apply');
      expect(t.widget<TextButton>(review).onPressed,isNotNull);
      expect(reviews,isEmpty);
      expect(extract,findsNothing);
      await t.tap(review);await t.pumpAndSettle();
      expect(reviews,[['clip','cue-b']]);
      expect(writes,isEmpty);
      expect(seeks,isEmpty);
      if(scenario=='unsafe'){
        expect(extract,findsNothing);
        expect(find.textContaining('安全に確認できません'),findsOneWidget);
      }else{
        expect(t.widget<Text>(k('highlights-910-original')).data,contains('2.750 秒 ～ 5.250 秒'));
        expect(t.widget<Text>(k('highlights-910-source')).data,contains('1.900 秒 ～ 4.400 秒'));
        expect(t.widget<Text>(k('highlights-910-target')).data,contains('7.200 秒 ～ 9.700 秒'));
        expect(find.textContaining('既存のレーンやクリップは移動・変更しません'),findsOneWidget);
        if(scenario=='picks-other'){
          await t.tap(k('highlights-909-pick-1'));await t.pumpAndSettle();
          expect(extract,findsNothing);expect(writes,isEmpty);
        }else if(scenario=='stale-tick'){
          await t.tap(seek);await t.pumpAndSettle();
          expect(seeks,[2750]);expect(t.widget<FilledButton>(extract).onPressed,isNull);
          expect(t.widget<FilledButton>(apply).onPressed,isNotNull);
          expect(writes,isEmpty);
        }else{
          await t.ensureVisible(extract);
          await t.tap(extract);await t.pumpAndSettle();
          expect(writes.single,{'op':'apply_transcript_highlight_extract910',
            'id':'clip','cue_id':'cue-b','expected_plan':receipt,'expected_revision':31,'expected_tick':2200});
          expect(extract,findsNothing);
          expect(find.textContaining(scenario=='changed-plan'?'再確認してください':'元の素材と配置は変更していません'),findsOneWidget);
        }
      }
      expect(t.takeException(),isNull);
    });
  }
}
