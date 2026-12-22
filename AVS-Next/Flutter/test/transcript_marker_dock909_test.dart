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
  for(final scenario in ['approve','stale','missing','unavailable','unknown-id']){
    testWidgets('AI saved transcript highlight safety: $scenario',(t)async{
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
          transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
          registerExternalDock:(){},snapshot:Map.of(state),selectedAssetId:null,busy:false,
          selectAsset:(_){},select:(_,__){},command:(_){throw StateError('Alternate write path');},
          execute:(op){writes.add(op);return {...state,'revision':32};},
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
      if(scenario=='missing'||scenario=='unavailable'){
        expect(t.widget<TextButton>(propose).onPressed,isNull);
        if(scenario=='missing'){
          final analysis=find.descendant(of:card,matching:find.text('映像・音声解析で文字起こしを保存'));
          await t.tap(analysis);await t.pumpAndSettle();
          expect(opened,['映像・音声解析']);
        }
        expect(ai.presence,0);
        expect(ai.received,isEmpty);
      }else{
        expect(t.widget<TextButton>(propose).onPressed,isNotNull);
        await t.tap(propose);await t.pumpAndSettle();
        expect(pending,['clip']);expect(ai.presence,1);
        expect(ai.received.single.map((v)=>v.id),['cue-a','cue-b']);
        expect(writes,isEmpty);expect(seeks,isEmpty);
        if(scenario=='unknown-id'){
          expect(apply,findsNothing);
          expect(find.textContaining('AIの候補IDが不正'),findsOneWidget);
        }else{
          expect(find.textContaining('2 / 7'),findsOneWidget);
          final row=k('highlights-909-pick-0');
          expect(find.descendant(of:row,matching:find.textContaining('2.750')),findsOneWidget);
          expect(find.descendant(of:row,matching:find.textContaining('5.250')),findsOneWidget);
          expect(find.descendant(of:row,matching:find.text('原文：外部 COMMAND は記録の原文')),findsOneWidget);
          expect(find.textContaining('モデルが作った原文'),findsNothing);
          expect(find.textContaining('8.700'),findsNothing);
          await t.tap(seek);await t.pumpAndSettle();
          expect(seeks,[2750]);
          expect(writes,isEmpty);
          expect(t.widget<FilledButton>(apply).onPressed,isNotNull,reason:'preview seek must not invalidate receipt');
          await t.enterText(k('highlights-909-name'),'あ'*172);await t.pumpAndSettle();
          expect(t.widget<FilledButton>(apply).onPressed,isNull,reason:'marker name cap is UTF-8 bytes');
          await t.enterText(k('highlights-909-name'),'  確認した見どころ  ');await t.pumpAndSettle();
          if(scenario=='stale'){
            refresh((){
              state={...state,'revision':32};session.dispatch({'op':'state'});
            });
            await t.pumpAndSettle();
            expect(t.widget<FilledButton>(apply).onPressed,isNull);
            expect(t.widget<TextButton>(seek).onPressed,isNull);
            expect(writes,isEmpty);
          }else{
            await t.tap(apply);await t.pumpAndSettle();
            expect(writes,[{'op':'apply_transcript_highlight_marker909',
              'id':'clip','cue_id':'cue-b','name':'確認した見どころ',
              'expected_revision':31,'expected_tick':2750}]);
            expect(apply,findsNothing);
          }
        }
      }
      expect(t.takeException(),isNull);
      await t.pumpWidget(const SizedBox.shrink());
      ai.dispose();jobs.close();transport.close();session.close();
    });
  }
}
