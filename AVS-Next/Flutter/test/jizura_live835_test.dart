import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/jizura_dock827.dart';
import 'package:avs_next/jizura_live835.dart';
import 'package:avs_next/jizura_mv833.dart';
import 'package:avs_next/jizura_preview829.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';

void main(){
 test('upstream lyric notation and 32-bit seed are stable',(){
  final v=jizuraNotation835('夜明けの色を/*覚えてる*!| memo');
  expect(v.text,'夜明けの色を覚えてる');expect(v.manual,['夜明けの色を','覚えてる']);
  expect(v.emphasis,['覚えてる']);expect(v.impact,isTrue);
  final draft=JizuraDraft829()..mv.enabled=true;
  final rows=[{'start':0,'duration':1800,'text':'夜明けの色を/覚えてる'}];
  final one=planJizura833(rows,1000,draft.mv),two=planJizura833(rows,1000,draft.mv);
  expect(two.map((v)=>[v.seed,v.layout,v.start,v.keys]),one.map((v)=>[v.seed,v.layout,v.start,v.keys]));
  expect(one.map((v)=>v.text),['夜明けの色を','覚えてる']);
  draft.dispose();
 });
 testWidgets('typing updates the same MV automatically, with no publish button',(t)async{
  final draft=JizuraDraft829()..mv.enabled=true;
  final nodes=<Json>[];
  Json snapshot()=>{'revision':1,'tick':0,'project':<String,dynamic>{'tick_rate':1000,'nodes':nodes,'assets':<Json>[],},'selection':<String>[]};
  final session=ProjectSession((_)=>snapshot(),(){}),jobs=ProductionJobs();session.dispatch({'op':'state'});
  final transport=ProjectTransport(readState:snapshot,canPlay:()=>true,seekCore:(_){},changed:(){},
   reportError:(_){},createAudio:()=>throw StateError('no audio needed'));
  final writes=<String?>[];
  await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:snapshot(),
    transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
    registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},
    execute:(_)=>throw StateError('fake sync fixture'),command:(_){},select:(_,__){},jizuraDraft829:draft,jizuraPlaced830:true,
    child:JizuraLive835(sync:(context,cuts,{required folder,required config,required alive,required soundAsset})async{
     expect(alive(),true);writes.add(folder);
     if(nodes.isEmpty)nodes.add({'id':'same-folder','asset':null,'parent':null,'legacy':{'jizura835':config}});
     return 'same-folder';
    },child:const Scaffold(body:Row(children:[
      Expanded(child:JizuraDock827()),Expanded(child:JizuraStyleDock833()),
    ]))))));
  const field=ValueKey('jizura-main-lyrics831');
  await t.enterText(find.byKey(field),'一行目');await t.pump(const Duration(milliseconds:375));await t.pumpAndSettle();
  expect(writes,[null]);expect(draft.mv.folder835,'same-folder');
  await t.enterText(find.byKey(field),'一行目\n二行目');await t.pump(const Duration(milliseconds:375));await t.pumpAndSettle();
  expect(writes,[null,'same-folder']);expect(nodes.length,1);
  expect(find.text('MVをタイムラインへ'),findsNothing);
  await t.pumpWidget(const SizedBox.shrink());draft.dispose();jobs.close();session.close();
 });
}

