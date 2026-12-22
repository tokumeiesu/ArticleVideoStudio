import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/dock_services.dart';
import 'package:avs_next/midi_docks.dart';
import 'package:avs_next/production_jobs.dart';
import 'package:avs_next/project_session.dart';
import 'package:avs_next/project_transfer.dart';
import 'package:avs_next/project_transport.dart';

void main(){
 test('MIDI names and accidentals across every octave including E/F and B/C',(){
  for(var p=0;p<128;p++){
   final name=pianoRollPitchName821(p);
   expect(pianoRollBlackKey821(p),name.contains('♯'),reason:'pitch $p');
   expect(pianoRollPitchAt821(pianoRollPitchY821(p)+11),p);
  }
  expect([0,4,5,11,12,59,60,64,65,127].map(pianoRollPitchName821),
   ['C-1','E-1','F-1','B-1','C0','B3','C4','E4','F4','G9']);
  final dark=ColorScheme.fromSeed(seedColor:Colors.blue,brightness:Brightness.dark);
  for(final natural in [59,60,64,65]){
   expect(pianoRollKeyColor821(natural).computeLuminance(),greaterThan(.8));
   expect(pianoRollGridColor821(natural,dark),dark.surfaceContainerLow);
  }
  expect(pianoRollKeyColor821(61).computeLuminance(),lessThan(.1));
  expect(pianoRollGridColor821(61,dark),isNot(dark.surfaceContainerLow));
  expect(pianoRollPitchAt821(-1),isNull);
  expect(pianoRollPitchAt821(128*22),isNull);
 });
 testWidgets('DAW piano roll scrolls and sends exact low pitches for mouse and touch',(tester)async{
  final jobs=ProductionJobs(),heard=<int>[],writes=<int>[];
  final session=ProjectSession((_)=>{},(){});
  final transport=ProjectTransport(readState:()=>session.state,canPlay:()=>false,
    seekCore:(_){},changed:(){},reportError:(_){},createAudio:()=>throw StateError('not playing'));
  final state=<String,dynamic>{'revision':1,'tick':0,'selection':[],'project':{
    'assets':[{'id':'asset','kind':'midi','name':'piano','path':'fixture.mid','legacy':{'midi_score':{
     'ppq':480,'tracks':1,'programs':List<int>.filled(16,0),'notes':<Json>[],'tempos':[{'tick':0,'us':500000}],'end':480}}}],
    'nodes':<Json>[],
  }};
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:DockServices(registerExternalDock:(){},jobs:jobs,
   transport:transport,transfers:ProjectTransfer(session),focus:session.focus,changeFolderFocus:session.focus.setFolder,
   snapshot:state,selectedAssetId:'asset',busy:false,selectAsset:(_){},execute:(_)=>{},command:(_){},select:(_,__){},
   child:PianoRollDock(onAudition:heard.add,commitNotes:(notes)async{writes.add(notes.last['pitch'] as int);})))));
  await tester.pumpAndSettle();
  final scroll=find.byKey(const ValueKey('piano-roll-pitches'));
  final bounds=tester.getRect(scroll);
  final start=Offset(bounds.left+160,bounds.center.dy);
  final ruler=find.byKey(const ValueKey('piano-roll-ruler'));
  final rulerY=tester.getTopLeft(ruler).dy;
  final pos=tester.widget<SingleChildScrollView>(scroll).controller!;
  final first=pos.offset;
  await tester.dragFrom(start,const Offset(0,-290),kind:PointerDeviceKind.touch);
  await tester.pumpAndSettle();
  expect(pos.offset,greaterThan(first));
  tester.binding.handlePointerEvent(PointerScrollEvent(position:start,scrollDelta:const Offset(0,5000)));
  await tester.pumpAndSettle();
  expect(pos.offset,pos.position.maxScrollExtent);
  expect(tester.getTopLeft(ruler).dy,rulerY);
  Offset point(int pitch,double x)=>Offset(x,bounds.top+pianoRollPitchY821(pitch)+11-pos.offset);
  for(final p in [36,12,0]){
   if(p==36){pos.jumpTo(pianoRollPitchY821(36)-100);await tester.pumpAndSettle();}
   if(p==12){pos.jumpTo(pos.position.maxScrollExtent);await tester.pumpAndSettle();}
   final key=point(p,bounds.left+20),grid=point(p,bounds.left+110);
   expect(bounds.contains(key),true);
   await tester.tapAt(key,kind:p==12?PointerDeviceKind.mouse:PointerDeviceKind.touch);
   await tester.tapAt(grid,kind:p==12?PointerDeviceKind.touch:PointerDeviceKind.mouse);
   await tester.pumpAndSettle();
  }
  expect(heard,[36,12,0]);expect(writes,[36,12,0]);
  await tester.pumpWidget(const SizedBox.shrink());
  transport.close();jobs.close();session.close();
 });
}
