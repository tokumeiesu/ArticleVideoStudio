import 'package:flutter_test/flutter_test.dart';
import '../lib/platform/macos_capture_adapter.dart';
void main(){
 test('own app never becomes system display',(){
  for(final available in [false,true]){
   expect(iosCapturePath762('system',available:available,audio:false),'self');
  }
 });
 test('system display only when supported and explicitly requested',(){
  expect(iosCapturePath762('monitor',available:true,audio:false),'display');
  for(final mode in ['monitor','window','application','unknown']){
   expect(()=>iosCapturePath762(mode,available:false,audio:false),throwsUnsupportedError);
  }
  for(final mode in ['window','application','unknown']){
   expect(()=>iosCapturePath762(mode,available:true,audio:false),throwsUnsupportedError);
  }
 });
 test('audio is opt-in and available only on a compatible system display route',(){
  expect(iosCapturePath762('monitor',available:true,audio:true,playbackAvailable:true),'display');
  expect(()=>iosCapturePath762('system',available:true,audio:true,playbackAvailable:true),throwsUnsupportedError);
  expect(()=>iosCapturePath762('monitor',available:false,audio:true,playbackAvailable:true),throwsUnsupportedError);
  for(final mode in ['system','monitor']){
   expect(()=>iosCapturePath762(mode,available:true,audio:true),throwsUnsupportedError);
  }
 });
}

