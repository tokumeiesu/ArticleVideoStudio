import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/live_capture_audio779.dart';

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('production pump consumes native playback and isolates native transport exception',()async{
  final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel=MethodChannel('avs.capture.screen');
  var calls=0;
  messenger.setMockMethodCallHandler(channel,(call) async{
   expect(call.method,'pollAudio');expect(call.arguments,{'id':'isolated'});
   if(++calls==1)return {'state':'receiving','blocks':[Uint8List.fromList([0,64,0,192])]};
   throw PlatformException(code:'CAPTURE');
  });
  addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
  final states=<String>[],pcm=<Uint8List>[];
  final pump=NativePlaybackPump779(read:()async=>await channel.invokeMapMethod<Object?,Object?>('pollAudio',{'id':'isolated'})??const {},closed:()=>false,publish:pcm.add,state:states.add);
  await pump.poll();await pump.poll();await pump.poll();
  expect(calls,2);expect(pcm.single,[0,64,0,192]);expect(states,['receiving','failed']);
 });
 test('late timeout and stop never publish audio or restart scope',()async{
  final pending=Completer<Map<Object?,Object?>>(),states=<String>[];
  var n=0;
  final pump=NativePlaybackPump779(read:(){n++;return pending.future;},closed:()=>false,publish:(_)=>fail('late PCM'),state:states.add,deadline:const Duration(milliseconds:10));
  final first=pump.poll();await pump.poll();await first;
  pending.complete({'state':'receiving','blocks':[Uint8List(4)]});await pump.poll();
  expect(n,1);expect(states,['failed']);
  var stopped=false;
  final other=Completer<Map<Object?,Object?>>();
  final stoppedPump=NativePlaybackPump779(read:()=>other.future,closed:()=>stopped,publish:(_)=>fail('closed'),state:(_)=>fail('closed'));
  final listen=stoppedPump.poll();stopped=true;other.complete({'state':'failed'});await listen;
 });
 test('malformed or failed packets never leak partial PCM',()async{
  for(final reply in [
   {'state':'receiving','blocks':[Uint8List(4),Uint8List(5)]},
   {'state':'failed','blocks':[Uint8List(4)]},
   {'state':'receiving','blocks':List.generate(7,(_)=>Uint8List(4))},
  ]){
   final states=<String>[];
   final pump=NativePlaybackPump779(read:()async=>reply,closed:()=>false,publish:(_)=>fail('partial PCM'),state:states.add);
   await pump.poll();expect(states,['failed']);
  }
 });
}

