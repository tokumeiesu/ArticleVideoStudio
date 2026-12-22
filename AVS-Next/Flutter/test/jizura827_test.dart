import '../lib/jizura_mv833.dart';
import '../lib/dock_transfer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/core.dart';
import '../lib/dock_registry.dart';
import '../lib/dock_services.dart';
import '../lib/jizura_dock827.dart';
import '../lib/jizura_preview829.dart';
import '../lib/play_view_dock.dart';
import '../lib/production_jobs.dart';
import '../lib/project_session.dart';
import '../lib/project_transfer.dart';
import '../lib/project_transport.dart';
import '../lib/raster_preview.dart';
import '../lib/workspace_profile.dart';

void main(){
 test('JIZURA remains registered and cue times use the shared rate',(){
   expect(primaryDockCatalog([]),contains('JIZURA'));
   expect(dockRegistration('JIZURA',[])!.builder!('JIZURA'),isA<JizuraDock827>());
   final cues=<Json>[{'start':1234,'duration':120,'text':'あ'},{'start':1460,'duration':20,'text':'い'}];
   expect([1233,1234,1353,1354,1460,1480].map((t)=>jizuraCue827(cues,t)),[-1,0,0,-1,1,-1]);
   expect(jizuraClock827(490,240),'00:02.041');
 });
 testWidgets('existing Play View alone displays the JIZURA draft and seeks in both directions',(t)async{
  final draft=JizuraDraft829()..mv.enabled=true;
  var tick=0,open=true,placed=true;
  final project=<String,dynamic>{'tick_rate':1000,'nodes':[
    {'id':'audio-clip','asset':'audio-asset','start':0,'duration':1500,'visible':true},
    {'id':'published','asset':'png','start':1100,'duration':200,'visible':true,
      'legacy':{'subtitle_link439':{'source':'audio-clip','status':'linked'}}},
  ],'assets':[
    {'id':'audio-asset','kind':'audio','legacy':{'MediaAnalysis':
      {'duration':1.5,'peak':1,'silence':<Json>[],'segments':[
        {'start':.5,'end':.8,'text':'第一行'},{'start':1.1,'end':1.3,'text':'第二行'},
      ]}}},
  ]};
  Json snapshot()=>{'project':project,'tick':tick,'revision':1,'selection':['audio-clip'],
    // A real native composite row has the placement id. Use an invisible fixture
    // kind so the test asserts the link without decoding an actual PNG.
    'composite_preview':<Json>[]};
  final session=ProjectSession((_)=>snapshot(),(){}),jobs=ProductionJobs();
  session.dispatch({'op':'state'});
  late StateSetter host;
  final transport=ProjectTransport(readState:snapshot,canPlay:()=>true,
    seekCore:(v)=>host(()=>tick=v),changed:(){},reportError:(_){},
    createAudio:()=>throw StateError('no audio in this test'));
  await t.pumpWidget(MaterialApp(home:StatefulBuilder(builder:(c,set){
   host=set;
   return DockServices(transport:transport,snapshot:snapshot(),transfers:ProjectTransfer(session),
    focus:session.focus,changeFolderFocus:(_,__)=>false,registerExternalDock:(){},
    jobs:jobs,selectedAssetId:'audio-asset',busy:false,selectAsset:(_){},
    execute:(_)=>throw StateError('draft must never dispatch an edit'),
    command:(_){},select:(_,__){},jizuraDraft829:draft,jizuraPlaced830:placed,
    child:Scaffold(body:Row(children:[
      if(open)Expanded(child:dockRegistration('JIZURA',[])!.builder!('JIZURA')),
      Expanded(child:PlayViewDock(settings:const PreviewViewSettings(),
        onSettings:(_){},options:const SizedBox.shrink())),
      const Expanded(child:JizuraStyleDock833()),
      const Draggable<PoolAssetDrag>(data:PoolAssetDrag('audio-asset',1),
        feedback:Material(child:Text('drag')),child:Text('pool source')),

    ])));
  })));
  await t.pump();
  const key=ValueKey('jizura-mv-preview833');
  expect(find.descendant(of:find.byType(JizuraDock827),matching:find.byType(RasterPreview)),findsNothing);
  expect(find.byType(RasterPreview),findsOneWidget);
  expect(find.text('Whisper補助'),findsNothing);
  expect(find.text('プレイビュードック'),findsNothing);
  expect(find.byKey(key),findsNothing);
  // This is also the authoritative receiver reached by the custom timeline gesture.
  draft.mv.acceptDrag!.call(const HierarchyDrag('audio-clip',1));
  await t.pump();
  expect(draft.manual.rows.map((e)=>e.start),[500,1100]);
  transport.seek(575);
  await t.pump();
  expect(find.text('00:00.575'),findsOneWidget);
  expect(find.descendant(of:find.byType(PlayViewDock),matching:find.byKey(key)),findsOneWidget);
  expect((t.widget<CustomPaint>(find.byKey(key)).painter as JizuraMvPainter833).cut.text,'第一行');
  final editor=find.byKey(const ValueKey('jizura-left-scroll839'));
  final scroll=find.descendant(of:editor,matching:find.byType(Scrollable)).first;
  await t.scrollUntilVisible(find.text('第二行'),120,scrollable:scroll);
  final row=find.ancestor(of:find.text('第二行'),matching:find.byType(ListTile)).first;
  await Scrollable.ensureVisible(t.element(row),alignment:.2);await t.pumpAndSettle();
  await t.tap(row);
  await t.pump();
  expect(tick,1100);
  expect((t.widget<CustomPaint>(find.byKey(key)).painter as JizuraMvPainter833).cut.text,'第二行');
  await t.pumpAndSettle();
  final themePicker=t.widget<DropdownButton<String>>(find.byKey(const ValueKey('jizura-upstream-theme837')));
  expect(themePicker.items!.map((x)=>x.value),['','lyricpv','kinetic','wa','horror','pop','ballad']);
  final style=find.byKey(const ValueKey('jizura-style-noir'));
  await t.ensureVisible(style);
  await t.tap(style);
  expect(draft.mv.style837,'noir');
  await t.pumpAndSettle();
  expect((t.widget<CustomPaint>(find.byKey(key)).painter as JizuraMvPainter833).cut.theme,JizuraTheme833.noir);
  final drop=find.byKey(const ValueKey('jizura-source833'));
  if(drop.evaluate().isEmpty){await t.scrollUntilVisible(drop,-100,scrollable:scroll);}else{await t.ensureVisible(drop);}
  final start=t.getCenter(find.text('pool source')),end=t.getCenter(drop);
  final finger=await t.startGesture(start);await finger.moveBy(const Offset(-60,0));await t.pump();
  await finger.moveTo(end);await t.pump();await finger.up();await t.pumpAndSettle();
  expect(draft.mv.clip,isNull);
  expect(draft.mv.asset,'audio-asset');
  expect(draft.manual.rows.map((e)=>e.start),[500,1100]); // don't overwrite edits
  // A tab switch disposes JIZURA while keeping it placed in the workspace.
  host(()=>open=false);await t.pumpAndSettle();
  expect(find.byType(JizuraDock827),findsNothing);
  expect(find.byKey(key),findsOneWidget);
  // Only removal from the active layout disables the shared draft.
  host(()=>placed=false);await t.pumpAndSettle();
  expect(find.byKey(key),findsNothing);
  await t.pumpWidget(const SizedBox.shrink());
  draft.dispose();jobs.close();session.close();
 });
}
