"""Actual Kotlin conversion test plus Android runner/source wiring. Not Android codec runtime."""
import importlib.util,pathlib,tempfile,subprocess,shutil,unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
class AndroidLiveRecording(unittest.TestCase):
 @unittest.skipUnless(shutil.which('kotlinc') and shutil.which('java'),'Kotlin unavailable')
 def test_actual_kotlin(self):
  with tempfile.TemporaryDirectory() as td:
   jar=pathlib.Path(td)/'test.jar'
   subprocess.run(['kotlinc',str(ROOT/'Adapters/Android/AvsLiveRecordPixels358.kt'),str(ROOT/'Tests/AndroidLiveRecord358Test.kt'),'-include-runtime','-d',str(jar)],check=True,timeout=90)
   subprocess.run(['java','-jar',str(jar)],check=True,timeout=20)
 def test_runner_migration(self):
  spec=importlib.util.spec_from_file_location('adapter358',ROOT/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
  with tempfile.TemporaryDirectory() as td:
   app=pathlib.Path(td);k=app/'android/app/src/main/kotlin/com/avs/MainActivity.kt';k.parent.mkdir(parents=True);k.write_text('package com.avs\n\nclass MainActivity : FlutterActivity() {}\n')
   a.install_studio_adjacent(app);first=k.read_text();a.install_studio_adjacent(app);self.assertEqual(first,k.read_text())
   for name in ('AvsLiveRecord358.kt','AvsLiveRecordPixels358.kt'):self.assertEqual(k.with_name(name).read_text(),'package com.avs\n'+(ROOT/'Adapters/Android'/name).read_text())
   old='\n'.join(l for l in first.split('\n') if 'liveRecorder358' not in l);k.write_text(old);a.install_studio_adjacent(app);self.assertEqual(first,k.read_text())
 def test_common_output_and_native_guards(self):
  read=lambda p:(ROOT/p).read_text();r=read('Flutter/lib/live_recording.dart');m=read('Flutter/lib/main.dart');d=read('Flutter/lib/media_source_dock.dart');a=read('Flutter/lib/platform/android_live_recording.dart');k=read('Adapters/Android/AvsLiveRecord358.kt')
  for token in ['nativeAndroidRecording||liveStreamingSupported','if(stream!=null&&!liveStreamingSupported)','await native.open','await native.video','native.audio(packet.bytes,packet.ptsUs)','await native.finish()','await native?.abort()','await fillNative(stats.audioFrames~/48000*fps)']:self.assertIn(token,r)
  for token in ['onStream:liveStreamingSupported?startLiveStream:null','AVS exports','File(recordingPath)']:self.assertIn(token,m)
  self.assertIn("platform.nativeAndroidRecording534?'MP4 / Hybrid MP4 録画（試験版）'",d);self.assertIn('avs.live.record.android',a)
  for token in ['AvsAndroidAv1Route784.allowed(Build.VERSION.SDK_INT,hevc,file!=null,hybrid)','Build.VERSION.SDK_INT>=34','isHardwareAccelerated','isSoftwareOnly','areSizeAndRateSupported','getInputImage','copyPlane','createNewFile()','MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4','pending.size<256','8*1024*1024','nextVideo*48000L==nextAudio*fps','BUFFER_FLAG_END_OF_STREAM','samples[0]==nextVideo','Executors.newSingleThreadExecutor','s.id==id','worker.shutdown()']:self.assertIn(token,k)
  self.assertNotIn('hybrid_fragmented',k)
if __name__=='__main__':unittest.main(verbosity=2)
