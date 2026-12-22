import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/workspace_profile.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/play_view_dock.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/workspace_shortcuts.dart';

void main() {
  testWidgets('PlayView play and Space share the silent motion transport; lyric Space stays local',(t) async {
    var tick=0,deviceStarts=0,toggles=0;
    final errors=<String>[];
    final lyrics=TextEditingController(text:'\u3042\u3042\u3042\n\u3042\u3042\u3042');
    final rebuild=ValueNotifier<int>(0);
    Json state()=>{'revision':1,'tick':tick,'selection':<String>[], 'project':<String,dynamic>{
      'tick_rate':1000,'lanes':[{'id':'lane'}],'assets':[{'id':'motion','kind':'video','path':'motion.avi','legacy':{'has_audio':false}}],
      'nodes':[{'id':'folder','parent':null,'start':0,'duration':1190},{'id':'clip','parent':'folder','asset':'motion','lane':'lane','start':0,'duration':1190}]
    }};
    final jobs=ProductionJobs(),session=ProjectSession((_)=>state(),(){});
    session.dispatch({'op':'state'});
    final transport=ProjectTransport(readState:state,canPlay:()=>true,seekCore:(v){tick=v;rebuild.value++;},
      changed:()=>rebuild.value++,reportError:errors.add,createAudio:(){deviceStarts++;throw StateError('silent AVI');});
    final chrome=PlayViewChrome590();
    await t.pumpWidget(MaterialApp(home:ValueListenableBuilder<int>(valueListenable:rebuild,builder:(context,value,_)=>
      DockServices(transport:transport,snapshot:state(),transfers:ProjectTransfer(session),focus:session.focus,
        changeFolderFocus:(_,__)=>false,registerExternalDock:(){},jobs:jobs,selectedAssetId:null,busy:false,
        selectAsset:(_){},execute:(_)=><String,dynamic>{},command:(_){},select:(_,__) {},
        child:Focus(autofocus:true,onKeyEvent:(_,e)=>handleWorkspaceTransport841(e,(){toggles++;transport.toggle();}),
          child:Scaffold(body:Column(children:[
            TextField(controller:lyrics,key:const ValueKey('lyrics')),
            SizedBox(height:42,child:chrome.header()),
            Expanded(child:PlayViewDock(key:chrome.key,chrome:chrome,settings:const PreviewViewSettings(),onSettings:(_){},options:const SizedBox.shrink())),
          ])))))));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('lyrics')));await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    expect(shortcutInputFocused(),isTrue);expect(toggles,0);
    t.testTextInput.enterText('\u3042 \u3042\u3042');await t.pump();
    expect(lyrics.text,contains(' '));
    await t.tap(find.byIcon(Icons.play_arrow));await t.pump();
    expect(transport.running,isTrue);
    await t.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:80)));
    await t.pump(const Duration(milliseconds:17));expect(tick,greaterThan(0));
    await t.sendKeyEvent(LogicalKeyboardKey.space);await t.pump();
    expect(transport.running,isFalse);expect(toggles,1);
    final stopped=tick;await t.pump(const Duration(milliseconds:200));expect(tick,stopped);
    await t.sendKeyDownEvent(LogicalKeyboardKey.space);await t.pump();expect(transport.running,isTrue);
    await t.sendKeyRepeatEvent(LogicalKeyboardKey.space);await t.sendKeyUpEvent(LogicalKeyboardKey.space);await t.pump();
    expect(toggles,2);expect(transport.running,isTrue);expect(deviceStarts,0);expect(errors,isEmpty);
    await t.pumpWidget(const SizedBox.shrink());transport.close();chrome.dispose();lyrics.dispose();jobs.close();session.close();rebuild.dispose();
  });
}

