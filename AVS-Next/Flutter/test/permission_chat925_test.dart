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
 for(final scenario in ['default-off','on','revoked']){
  testWidgets('permission mode via AI chat: $scenario',(t)async{
   final project=<String,dynamic>{'tick_rate':1000,'lanes':[{'id':'lane','name':'Lane'}],
    'nodes':[{'id':'a','name':'元音声','asset':'wav','parent':null,'lane':'lane','start':0,'duration':7000,'source_in':0}],
    'assets':[{'id':'wav','name':'WAV','kind':'video'}]};
   Json snapshot={'revision':31,'tick':2100,'project':project,'selection':['a']};
   final session=ProjectSession((op)=>op['op']=='preview_video_agent437'?{'revision':31,'tick':2100,'changes':<Json>[]}:snapshot,(){});session.dispatch({'op':'state'});
   final transport=ProjectTransport(readState:()=>snapshot,canPlay:()=>false,seekCore:(_){},
      changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
   final ai=AiProduction(),jobs=ProductionJobs();
   final writes=<Json>[];

   await t.binding.setSurfaceSize(const Size(1080,2400));
   addTearDown(()=>t.binding.setSurfaceSize(null));
   await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(ctx,setState){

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
   if(scenario!='default-off')await say('全て許可モードをON');
   if(scenario=='revoked')await say('全て許可モードをOFF');
   await say('再生ヘッドで分割');
   if(scenario=='on'){
    expect(writes.single['op'],'apply_video_agent436');
    expect(writes.single['steps'],[{'action':'split','id':'a','at':2100}]);
   }else{
    expect(writes,isEmpty);
    await say('カット案を適用');
    expect(writes.single['op'],'apply_video_agent436');
   }
  });
 }
}
