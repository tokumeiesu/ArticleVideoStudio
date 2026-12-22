import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/dock_services.dart';
import '../lib/jizura_dock827.dart';
import '../lib/jizura_manual831.dart';
import '../lib/jizura_preview829.dart';
import '../lib/play_view_dock.dart';
import '../lib/production_jobs.dart';
import '../lib/project_session.dart';
import '../lib/project_transfer.dart';
import '../lib/project_transport.dart';
import '../lib/workspace_profile.dart';
void main(){
 test('timed LRC/SRT preserves declared offsets, gaps and multiline cue text',(){
  final l=importJizura831('[offset:100]\n[00:01.25][00:04.5]はじめ\n[00:09.00]つぎ','lrc',1000);
  expect(l.map((r)=>r.start),[1350,4600,9100]);expect(l.first.duration,3250);
  final s=importJizura831('1\r\n00:00:02,100 --> 00:00:03,500\r\n一行\r\n二行\r\n\r\n2\r\n00:00:06,000 --> 00:00:07,500\r\nおわり','srt',1000);
  expect(s.first,(start:2100,duration:1400,text:'一行\n二行'));
  expect(s.last.start,6000);
  expect(()=>importJizura831('1\n00:00:03,000 --> 00:00:02,000\nbad','srt',1000),throwsFormatException);
 });
 test('tap sync and individual timing changes use measured ticks instead of overwriting text',(){
  final m=JizuraManual831();
  m.input.text='歌詞1\n歌詞2';
  m.write(m.input.text,100,1000);
  expect(m.rows.map((x)=>x.start),[500,1810]);
  m.tapAt(110);m.tapAt(920);
  expect(m.rows.first.duration,810);
  expect(m.rows.last.start,920);
  m.edit(1,1100,800);
  expect(m.rows.last,(start:1100,duration:800,text:'歌詞2'));
  m.useWhisper(true);expect(m.input.text,'歌詞1\n歌詞2');
  m.dispose();
 });
 testWidgets('typing lyrics without any media populates only the shared preview, and survives a tab switch',(t)async{
  var tick=750,showEditor=true,showRendered=false;
  final draft=JizuraDraft829();
  final project=<String,dynamic>{'tick_rate':1000,'nodes':[
    {'id':'published','asset':'png','start':750,'duration':2500,'visible':true},
  ],'assets':[
    {'id':'png','kind':'image','legacy':{'jizura_manual831':true,'subtitle436':{'text':'自分の歌詞'}}}
  ]};
  Json snapshot()=>{'project':project,'tick':tick,'revision':1,'selection':<String>[],
    'composite_preview':<Json>[if(showRendered){'id':'published','kind':'fixture'}]};
  final session=ProjectSession((_)=>snapshot(),(){}),jobs=ProductionJobs();
  session.dispatch({'op':'state'});
  late StateSetter host;
  final transport=ProjectTransport(readState:snapshot,canPlay:()=>true,
   seekCore:(v)=>host(()=>tick=v),changed:(){},reportError:(_){},
   createAudio:()=>throw StateError('lyrics need no ASR or audio'));
  await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(c,set){
   host=set;
   return DockServices(transport:transport,snapshot:snapshot(),transfers:ProjectTransfer(session),
    focus:session.focus,changeFolderFocus:(_,__)=>false,registerExternalDock:(){},
    jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},execute:(_)=>throw StateError('preview is not saved'),
    command:(_){},select:(_,__){},jizuraDraft829:draft,jizuraPlaced830:true,
    child:Scaffold(body:Row(children:[if(showEditor)const Expanded(child:JizuraDock827()),
      Expanded(child:PlayViewDock(settings:const PreviewViewSettings(),
         onSettings:(_){},options:const SizedBox.shrink()))])));
  })));
  const key=ValueKey('jizura-shared-caption829'),input=ValueKey('jizura-main-lyrics831');
  await t.enterText(find.byKey(input),'自分の歌詞\n続き');
  transport.seek(draft.manual.rows.first.start);
  await t.pump();
  expect(t.widget<Text>(find.byKey(key)).data,'自分の歌詞');
  final cue=draft.manual.rows.first;
  (project['nodes'] as List).first['start']=cue.start;
  (project['nodes'] as List).first['duration']=cue.duration;
  (project['assets'] as List).first['legacy']['subtitle436']['text']=cue.text;
  host(()=>showRendered=true);await t.pump();
  expect(find.byKey(key),findsNothing);
  host(()=>showRendered=false);await t.pump();
  final view=find.byKey(const ValueKey('jizura-left-scroll839'));
  final scroll=find.descendant(of:view,matching:find.byType(Scrollable)).first;
  await t.scrollUntilVisible(find.text('続き'),100,scrollable:scroll);
  await t.ensureVisible(find.text('続き'));await t.pumpAndSettle();
  await t.tap(find.text('続き'));await t.pump();
  expect(tick,draft.manual.rows.last.start);
  expect(t.widget<Text>(find.byKey(key)).data,'続き');
  host(()=>showEditor=false);await t.pumpAndSettle();
  expect(t.widget<Text>(find.byKey(key)).data,'続き');
  host(()=>showEditor=true);await t.pumpAndSettle();
  expect(t.widget<TextField>(find.byKey(input)).controller?.text,'自分の歌詞\n続き');
  await t.pumpWidget(const SizedBox.shrink());
  draft.dispose();jobs.close();session.close();
 });
}
