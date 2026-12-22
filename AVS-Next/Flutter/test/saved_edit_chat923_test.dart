import 'package:avs_next/ai_docks.dart';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 for(final scenario in ['edge','inner','stale','invalid','cancel']){
  testWidgets('saved edit via real AI chat: $scenario',(t)async{
   final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'lane','name':'Lane'}],
    'nodes':[{'id':'a','name':'元音声','asset':'wav','parent':null,'lane':'lane','start':0,'duration':7000,'source_in':0}],
    'assets':[{'id':'wav','name':'WAV','kind':'audio'}]};
   Json snapshot={'revision':31,'tick':2100,'project':project,'selection':['a']};
   final session=ProjectSession((_)=>snapshot,(){});session.dispatch({'op':'state'});
   final transport=ProjectTransport(readState:()=>snapshot,canPlay:()=>false,seekCore:(_){},
      changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
   final ai=AiProduction(),jobs=ProductionJobs();
   final writes=<Json>[];
   late StateSetter change;
   await t.binding.setSurfaceSize(const Size(1080,2400));
   addTearDown(()=>t.binding.setSurfaceSize(null));
   await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(ctx,setState){
     change=setState;
     return DockServices(ai:ai,jobs:jobs,transport:transport,focus:session.focus,transfers:ProjectTransfer(session),
       snapshot:snapshot, selectedAssetId:null,busy:false,
       selectAsset:(_){},select:(_,__){},registerExternalDock:(){},changeFolderFocus:(_,__)=>false,
       command:(_){throw StateError('non-validated path');},
       planEdgeSilence905:(_)=>{'head':200,'tail':250},
       planInnerSilence906:(_)=>{'ranges':[{'start':900,'duration':800},{'start':3800,'duration':900}],
         'blocked':[{'start':2300,'duration':800,'reason':'linked_caption_overlap'}]},
       execute:(op){writes.add(op);return snapshot;},
       child:const Scaffold(body:AiEditDock()));
   })));
   await t.pumpAndSettle();
   Future<void> say(String text)async{
     await t.enterText(find.byType(TextField),text);await t.pump();
     await t.tap(find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='送信'));await t.pumpAndSettle();
   }
   expect(find.byKey(const ValueKey('edge-silence-905')),findsNothing);
   expect(find.byKey(const ValueKey('inner-silence-906')),findsNothing);
   if(scenario=='edge'){
     await say('前後の無音をカットして');
     expect(writes,isEmpty);
     await say('前後の無音トリム案を適用');
     expect(writes.single,{'op':'apply_edge_silence905','id':'a','head':200,'tail':250,'expected_revision':31,'expected_tick':2100});
     return;
   }
   await say('途中の無音を調べて');
   expect(writes,isEmpty);
   await say(scenario=='invalid'?'途中の無音 #3 を詰めて':'途中の無音 #2 を詰めて');
   expect(writes,isEmpty);
   if(scenario=='stale'){
     change((){snapshot={...snapshot,'tick':3100};session.dispatch({'op':'state'});});
     await t.pumpAndSettle();
   }
   if(scenario=='cancel')await say('途中の無音案を破棄');
   await say('途中の無音案を適用');
   if(scenario!='inner'){expect(writes,isEmpty);return;}
   expect(writes.single['op'],'apply_inner_silence908');
   expect(writes.single['ranges'],[{'start':3800,'duration':900}]);
   expect((writes.single['expected_ranges'] as List).length,3);
  });
 }
}
