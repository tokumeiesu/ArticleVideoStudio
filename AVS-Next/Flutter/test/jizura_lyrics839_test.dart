
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/jizura_dock827.dart';
import 'package:avs_next/jizura_lyrics839.dart';
import 'package:avs_next/jizura_preview829.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';

void main(){
 test('Japanese and international syntax plus SRT/VTT gaps and CRLF',(){
  const text='[ti:題名]\n#コメント\n[00:01.00][00:02:00]*青*/そら!|注釈\n\n[간주 2초]\n最後！';
  final a=parseJizura839(text),b=parseJizura839(text.replaceAll('\n','\r\n'));
  expect(a.lines.map((l)=>l.text),b.lines.map((l)=>l.text));
  expect(a.meta['ti'],'題名');
  expect(a.lines.map((l)=>l.at),[1.0,2.0,null,null]);
  expect(a.lines.first.emphasis,['青']);expect(a.lines.first.note,'注釈');expect(a.lines.first.impact,true);
  expect(a.lines[2].instrumental,true);expect(a.lines[2].seconds,2);
  expect(a.lines[2].gap,true);expect(a.lines.last.impact,false);
  final converted=importSubtitles839('WEBVTT\r\n\r\n00:00.500 --> 00:01.000\r\n<b>太陽</b>\r\n\r\n00:03.250 --> 00:04.000\r\n♪夜♪\r\n');
  expect(converted,'[00:00.50]太陽\n[00:01.00][interlude]\n[00:03.25]夜\n[00:04.00][interlude 1]');
 });
 testWidgets('style pane displays and applies all upstream styles in order',(t)async{
  final draft=JizuraDraft829()..mv.enabled=true;
  Json snapshot()=>{'revision':1,'tick':0,'project':<String,dynamic>{'tick_rate':1000,'nodes':<Json>[],'assets':<Json>[]},'selection':<String>[]};
  final session=ProjectSession((_)=>snapshot(),(){}),jobs=ProductionJobs();session.dispatch({'op':'state'});
  final transport=ProjectTransport(readState:snapshot,canPlay:()=>true,seekCore:(_){},changed:(){},
   reportError:(_){},createAudio:()=>throw StateError('no audio needed'));
  await t.pumpWidget(MaterialApp(home:DockServices(transport:transport,snapshot:snapshot(),
   transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:(_,__)=>false,
   registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,selectAsset:(_){},
   execute:(_)=>snapshot(),command:(_){},select:(_,__){},jizuraDraft829:draft,jizuraPlaced830:true,
   child:const Scaffold(body:Align(alignment:Alignment.topLeft,child:SizedBox(width:430,child:JizuraStyleDock833()))))));
  await t.pumpAndSettle();
  final cat=jsonDecode(await rootBundle.loadString('assets/jizura/catalog837.json')) as Map;
  final ids=(cat['styles'] as List).map((x)=>(x as Map)['id'] as String).toList();
  expect(ids.length,27);
  expect(find.byWidgetPredicate((w)=>w.key is ValueKey<String>&&(w.key! as ValueKey<String>).value.startsWith('jizura-style-'))
   .evaluate().map((e)=>(e.widget.key! as ValueKey<String>).value.substring(13)),ids);
  for(final id in ids){
   final card=find.byKey(ValueKey('jizura-style-$id'));
   await t.ensureVisible(card);
   await t.tap(card);
   await t.pump();
   expect(draft.mv.style837,id);
  }
  await t.pumpWidget(const SizedBox.shrink());draft.dispose();jobs.close();session.close();
 });
}

