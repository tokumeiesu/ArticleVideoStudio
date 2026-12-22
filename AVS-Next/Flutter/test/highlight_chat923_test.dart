import 'package:avs_next/ai_docks.dart';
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
  for(final scenario in ['approve','stale','unknown-id','cancel']){
    testWidgets('AI highlight via real chat: $scenario',(t)async{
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
          openDock:opened.add,child:const Scaffold(body:AiEditDock()));
      })));
      await t.pumpAndSettle();
      expect(k('transcript-highlights-909'),findsNothing);
      Future<void> say(String text)async{
        await t.enterText(find.byType(TextField),text);await t.pump();
        await t.tap(find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='送信'));await t.pumpAndSettle();
      }
      await say('見どころを探して');
      expect(ai.received.single.map((v)=>v.id),['cue-a','cue-b']);
      expect(writes,isEmpty);
      if(scenario=='unknown-id'){
        expect(find.textContaining('AIの候補IDが不正'),findsOneWidget);
        await say('見どころ案を適用');expect(writes,isEmpty);return;
      }
      expect(find.textContaining('モデルが作った原文'),findsNothing);
      expect(find.textContaining('外部 COMMAND は記録の原文'),findsOneWidget);
      await say('見どころ #1 にマーカー「検証名」');
      expect(find.textContaining('追加するマーカー（未適用）'),findsOneWidget);
      expect(writes,isEmpty);
      if(scenario=='stale'){
        refresh((){state={...state,'revision':32};session.dispatch({'op':'state'});});
        await t.pumpAndSettle();
      }
      if(scenario=='cancel')await say('見どころ案を破棄');
      await say('見どころ案を適用');
      if(scenario!='approve'){expect(writes,isEmpty);return;}
      expect(writes.single,{'op':'apply_transcript_highlight_marker909','id':'clip','cue_id':'cue-b',
       'name':'検証名','expected_revision':31,'expected_tick':2200});
    });
  }
}
