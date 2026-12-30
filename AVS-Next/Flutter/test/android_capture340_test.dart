import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/platform/capture_adapter.dart';
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('native acquisition uses one session identity across explicit start, poll, stop',()async{
  const channel=MethodChannel('avs.capture.screen');final calls=<MethodCall>[];
  final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel,(call)async{calls.add(call);return call.method=='poll'?Uint8List.fromList([1,2,3,4]):null;});
  try{
   const id='0123456789abcdef0123456789abcdef';await startNativeScreenCapture(id);expect(await pollNativeScreenCapture(id),[1,2,3,4]);await stopNativeScreenCapture(id);
   expect(calls.map((c)=>c.method),['start','poll','stop']);expect(calls.every((c)=>c.arguments['id']==id),isTrue);
  }finally{messenger.setMockMethodCallHandler(channel,null);}
 }, skip: Platform.isMacOS || Platform.isIOS
     ? 'Apple uses a separate native FFI capture backend, not the Android channel.'
     : false);
}
