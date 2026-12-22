import 'dart:async';
import 'package:avs_next/core.dart';
import 'package:avs_next/preview_range_model848.dart';
import 'package:avs_next/project_transport.dart';
import 'package:avs_next/timeline_preview_range848.dart';
import 'package:avs_next/transport.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class Device848 implements TransportAudio,RangeRepeatAudio848{
 final out=StreamController<void>.broadcast(sync:true);
 int from=-1,end=-1,low=-1,frames=0;
 @override Stream<void> get completed=>out.stream;
 @override int get consumedFrames=>frames;
 @override Map<String,dynamic> get meters=>{};
 @override Future<Duration?> position()async=>Duration(microseconds:frames*1000000~/48000);
 @override Future<void> start(Json p,int t,int length,{bool repeat=false})async{from=t;end=t+length;}
 @override Future<void> startRangeRepeat848(Json p,int t,int end,int floor)async{from=t;this.end=end;low=floor;}
 @override Future<void> close()async{}
 @override void updateMix(List<Json> n){}
}
Json project848(bool on)=>{'tick_rate':1000,'legacy':{'preview_range848':{'start':400,'end':950,'enabled':on}},
'assets':[{'id':'a','kind':'audio','path':'fixture.wav'}],'lanes':[{'id':'l'}],
'nodes':[{'id':'n','asset':'a','parent':null,'start':0,'duration':2000,'lane':'l'}]};
void main(){
 test('half-open clock loop starts at exact nonzero audio frame',(){
   expect(previewTick(800,149,950,repeat:true,floor:400),949);
   expect(previewTick(800,150,950,repeat:true,floor:400),400);
   expect(pcmRepeatTick(800,7200,1000,950,floor:400),400);
   expect(pcmRepeatTick(800,7200+48,1000,950,floor:400),401);
   expect(pcmRepeatTick(800,7200+48*550,1000,950,floor:400),400);
   expect(readPreviewRange848(project848(true))?.end,950);
 });
 test('transport uses the same native/preview boundaries, disables cleanly, and ignores for overdub',()async{
   var tick=200;var project=project848(true);
   final devices=<Device848>[],errs=<String>[];
   final t=ProjectTransport(readState:()=>{'tick':tick,'project':project},canPlay:()=>true,seekCore:(v)=>tick=v,
     changed:(){},reportError:errs.add,createAudio:(){final d=Device848();devices.add(d);return d;});
   t.setRepeat(true);await t.toggle();expect(tick,400);
   expect((devices.single.from,devices.single.end,devices.single.low),(400,950,400));
   devices.single.frames=48*550;await Future<void>.delayed(const Duration(milliseconds:40));expect(tick,400);
   devices.single.frames+=4800;await Future<void>.delayed(const Duration(milliseconds:40));expect(tick,500);
   await t.stopAndDrain();
   t.setRepeat(false);tick=300;await t.toggle();expect((devices.last.from,devices.last.end),(400,950));
   devices.last.out.add(null);await Future<void>.delayed(Duration.zero);expect(tick,950);expect(t.running,isFalse);
   tick=200;await t.toggle(ignorePreviewRange848:true);expect((devices.last.from,devices.last.end),(200,2000));
   await t.stopAndDrain();
   project=project848(false);tick=200;await t.toggle();expect((devices.last.from,devices.last.end),(200,2000));
   expect(errs,isEmpty);t.close();
 });
 testWidgets('P and reverse touch drag set a range; typing P does not intercept a text field',(t)async{
   const field=ValueKey('t848');
   var armed=false,cleared=0;
   (int,int,int)? chosen;
   await t.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(ctx,set)=>Column(children:[
    PreviewRangeKeys848(enabled:true,armed:armed,
      onArm:()=>set(()=>armed=true),onClear:()=>set((){cleared++;armed=false;}),onCancel:()=>set(()=>armed=false),
      child:PreviewRangeRuler848(range:null,armed:armed,origin:0,span:1000,total:1000,revision:3,
        onSet:(a,b,r)=>set((){chosen=(a,b,r);armed=false;}),onCancel:()=>set(()=>armed=false),
        child:const SizedBox(height:32,width:double.infinity,child:Text('ruler')))),
    const TextField(key:field),
   ])))));
   await t.tap(find.text('ruler'));await t.sendKeyEvent(LogicalKeyboardKey.keyP);await t.pump();
   final drag=find.byKey(const ValueKey('preview-range-drag848'));
   final box=t.getRect(drag);
   final g=await t.startGesture(Offset(box.left+box.width*.8,box.center.dy));
   await g.moveBy(Offset(-box.width*.65,0));await t.pump();await g.up();await t.pump();
   expect(chosen,isNotNull);expect(chosen!.$1,lessThan(chosen!.$2));expect(chosen!.$3,3);
   await t.tap(find.text('ruler'));
   await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
   await t.sendKeyEvent(LogicalKeyboardKey.keyP);
   await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
   expect(cleared,1);
   await t.tap(find.byKey(field));await t.sendKeyEvent(LogicalKeyboardKey.keyP);await t.pump();
   expect(drag,findsNothing);
 });
}

