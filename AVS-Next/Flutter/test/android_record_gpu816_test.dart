import 'dart:typed_data';
import 'package:avs_next/platform/android_live_recording.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('recording begin sends first graph; native RGBA choice accepts slot zero once',()async{
   final calls=<MethodCall>[];
   const channel=MethodChannel('avs.live.record.android');
   final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
   messenger.setMockMethodCallHandler(channel,(call)async{
     calls.add(call);
     return call.method=='begin'?{'id':12,'encoder':'hardware-codec / RGBA','gpuInput':false}:false;
   });
   addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
   final recorder=AndroidLiveRecording()..firstGpuRequest816='{"gpu":"unsupported test graph"}';
   final encoder=await recorder.open(path:'test.mp4',width:64,height:64,fps:30,bitrate:400,hevc:true,mode:'hardware');
   expect(encoder,'hardware-codec / RGBA');
   expect(recorder.gpuInput,isFalse);
   expect(calls.single.arguments['firstGpuRequest816'],contains('unsupported test graph'));
   expect(calls.single.arguments['mode'],'hardware');
   await recorder.video(Uint8List(64*64*4),0);
   await recorder.finish();
   expect(calls.map((e)=>e.method),['begin','video','finish']);
   expect(calls[1].arguments['pts'],0);
 });
}
