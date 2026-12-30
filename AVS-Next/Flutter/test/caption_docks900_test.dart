import 'package:avs_next/ai_docks.dart';
import 'package:avs_next/ai_production.dart';
import 'package:avs_next/speech_production.dart';
import 'package:avs_next/caption_dock900.dart';
import 'package:avs_next/caption_flow900.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/subtitles436.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/localized_app.dart';

Finder key(String name)=>find.byKey(ValueKey(name));

void main(){
  for(final code in ['en','ja']) {
  testWidgets('two caption docks share a draft and only commit after a click ($code)',(t) async {
    final draft=CaptionDraft900();
    final saved=< (String,int,SubtitleStyle827) >[];
    final restyled=< (String,SubtitleStyle827) >[];
    final opened=<String>[];
    final node=<String,dynamic>{'id':'caption','name':'Old caption','asset':'still','lane':'base',
      'parent':null,'start':4000,'duration':22000};
    final project=<String,dynamic>{'tick_rate':48000,
      'lanes':[{'id':'base','name':'Base'}],'nodes':[node],
      'assets':[{'id':'still','kind':'image','name':'Old caption',
        'legacy':{'subtitle436':{'text':'Already on timeline','style900':'amber'}}}],
    };
    final state=<String,dynamic>{'project':project,'tick':60000,'revision':4,'selection':['caption']};
    final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
    final jobs=ProductionJobs();
    final transport=ProjectTransport(readState:()=>state,canPlay:()=>false,seekCore:(_){},
      changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
    await t.binding.setSurfaceSize(const Size(780,760));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await t.pumpWidget(localizedTestApp(Locale(code),DockServices(caption900:draft,
      jobs:jobs,transport:transport,transfers:ProjectTransfer(session),focus:session.focus,
      changeFolderFocus:(_,__)=>false,registerExternalDock:(){},snapshot:state,
      selectedAssetId:null,busy:false,selectAsset:(_){},select:(_,__){},
      command:(_)=>throw StateError('Unexpected direct mutation.'),
      execute:(Json op)=>throw StateError('Unexpected native operation: $op'),
      openDock:opened.add,
      child:Scaffold(body:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Expanded(child:CaptionCreateDock900(
          create:(_,v,len,style)async{saved.add((v,len,style));},
          restyle:(_,v,style)async{restyled.add((v,style));})),
        Expanded(child:CaptionPresetDock900(
          restyle:(_,v,style)async{restyled.add((v,style));})),
      ])))));
    await t.pumpAndSettle();
    expect(key('caption-900-create'),findsOneWidget);
    expect(key('caption-900-presets'),findsOneWidget);
    expect(find.textContaining('1.250 s'),findsOneWidget);

    for(final style in SubtitleStyle827.values){
      expect(key('caption-900-preset-${style.name}'),findsOneWidget);
    }
    await t.tap(find.byKey(captionOpenPresetsKey900));await t.pumpAndSettle();
    expect(opened,['caption_presets900']);

    await t.tap(key('caption-900-preset-caution'));await t.pumpAndSettle();
    expect(draft.style,SubtitleStyle827.caution);
    expect(restyled,isEmpty);
    await t.enterText(key('caption-900-text'),'  Caption at the playhead  ');
    await t.enterText(key('caption-900-seconds'),'2.75');await t.pumpAndSettle();
    expect(t.widget<TextField>(key('caption-900-seconds')).controller!.text,'2.75');
    expect(draft.seconds,2.75);
    expect(saved,isEmpty);
    final place=key('caption-900-place');
    await t.ensureVisible(place);await t.tap(place);await t.pumpAndSettle();
    expect(saved,[('Caption at the playhead',132000,SubtitleStyle827.caution)]);

    await t.tap(key('caption-900-preset-apply'));await t.pumpAndSettle();
    expect(restyled,[('Already on timeline',SubtitleStyle827.caution)]);
    await t.tap(key('caption-900-load-selection'));await t.pumpAndSettle();
    expect(draft.text,'Already on timeline');
    expect(draft.style,SubtitleStyle827.amber);
    final captionScroll=find.descendant(
      of:key('caption-900-create'),matching:find.byType(Scrollable)).first;
    t.state<ScrollableState>(captionScroll).position.jumpTo(0);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(key('caption-900-text'),140,scrollable:captionScroll);
    expect(t.widget<TextField>(key('caption-900-text')).controller!.text,draft.text);
    await t.scrollUntilVisible(key('caption-900-seconds'),140,scrollable:captionScroll);
    await t.enterText(key('caption-900-seconds'),'0');await t.pumpAndSettle();
    await t.scrollUntilVisible(place,140,scrollable:captionScroll);
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(place).onPressed,isNull);
    expect(saved,hasLength(1));
    expect(t.takeException(),isNull);
    await t.pumpWidget(const SizedBox.shrink());
    draft.dispose();jobs.close();transport.close();session.close();
  });
  }
  testWidgets('AI caption stays unapplied and reads into a new speech turn only on click',(t) async{
    final draft=CaptionDraft900()..setSeconds(3.5)..setStyle(SubtitleStyle827.mint);
    final speech=SpeechProduction()..addTurn(0,text:'Keep this existing turn');
    final open=<String>[];
    var llmCalls=0;final ai=AiProduction(localModelName:()async{llmCalls++;return null;});
    final state=<String,dynamic>{'revision':3,'tick':1700,'selection':<String>[],
      'project':<String,dynamic>{'tick_rate':1000,'nodes':<Json>[],'assets':<Json>[],'lanes':<Json>[]}};
    final session=ProjectSession((_)=>state,(){});session.dispatch({'op':'state'});
    final jobs=ProductionJobs(), transport=ProjectTransport(readState:()=>state,canPlay:()=>false,
      seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw UnimplementedError());
    var writes=0;
    await t.binding.setSurfaceSize(const Size(950,1100));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home:DockServices(caption900:draft,ai:ai,speech:speech,
      jobs:jobs,transport:transport,transfers:ProjectTransfer(session),focus:session.focus,
      changeFolderFocus:(_,__)=>false,registerExternalDock:(){},snapshot:state,selectedAssetId:null,
      busy:false,selectAsset:(_){},select:(_,__){},command:(_){writes++;},
      execute:(_){writes++;return state;},openDock:open.add,
      child:const Scaffold(body:AiEditDock()))));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField),'テロップ追加：「字幕から読み上げ」');
    await t.pumpAndSettle();
    await t.tap(find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='送信'));await t.pumpAndSettle();
    expect(find.text('字幕から読み上げ'),findsOneWidget);
    expect(find.textContaining('3.500'),findsOneWidget);
    expect(writes,0);
    expect(llmCalls,0);
    expect(speech.turns.map((v)=>v.text),['Keep this existing turn']);
    await t.enterText(find.byType(TextField),'読み上げ原稿へ追記');await t.pump();
    await t.tap(find.byWidgetPredicate((w)=>w is IconButton&&w.tooltip=='送信'));await t.pumpAndSettle();
    expect(speech.turns.map((v)=>v.text),['Keep this existing turn','字幕から読み上げ']);
    expect(writes,0);
    expect(open,hasLength(1));
    expect(t.takeException(),isNull);
    await t.pumpWidget(const SizedBox.shrink());
    speech.dispose();ai.dispose();draft.dispose();jobs.close();transport.close();session.close();
  });
}
