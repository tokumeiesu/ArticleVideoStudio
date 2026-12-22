"""Compile actual pure Kotlin journal; source/runner integration, not Android MediaMuxer runtime."""
import importlib.util,pathlib,tempfile,subprocess,shutil,unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
class Journal(unittest.TestCase):
 @unittest.skipUnless(shutil.which('kotlinc') and shutil.which('java'),'Kotlin unavailable')
 def test_actual_journal(self):
  with tempfile.TemporaryDirectory() as td:
   jar=pathlib.Path(td)/'journal.jar'
   subprocess.run(['kotlinc',str(ROOT/'Adapters/Android/AvsEncodedJournal359.kt'),str(ROOT/'Tests/AndroidEncodedJournal359Test.kt'),'-include-runtime','-d',str(jar)],check=True,timeout=90)
   subprocess.run(['java','-jar',str(jar)],check=True,timeout=40)
   crashed=pathlib.Path(td)/'crash.mp4.avsrec'
   result=subprocess.run(['java','-jar',str(jar),'crash',str(crashed)],timeout=15);self.assertEqual(result.returncode,73)
   subprocess.run(['java','-jar',str(jar),'recover',str(crashed)],check=True,timeout=15)
 def test_runner(self):
  spec=importlib.util.spec_from_file_location('adapter359',ROOT/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
  with tempfile.TemporaryDirectory() as td:
   app=pathlib.Path(td);k=app/'android/app/src/main/kotlin/com/avs/MainActivity.kt';k.parent.mkdir(parents=True);k.write_text('package com.avs\n\nclass MainActivity : FlutterActivity() {}\n')
   a.install_studio_adjacent(app);first=k.read_text();journal=k.with_name('AvsEncodedJournal359.kt');self.assertEqual(journal.read_text(),'package com.avs\n'+(ROOT/'Adapters/Android/AvsEncodedJournal359.kt').read_text());journal.unlink();a.install_studio_adjacent(app);self.assertEqual(first,k.read_text());self.assertTrue(journal.exists())
 def test_wiring(self):
  read=lambda p:(ROOT/p).read_text();k=read('Adapters/Android/AvsLiveRecord358.kt');r=read('Flutter/lib/live_recording.dart');m=read('Flutter/lib/main.dart');d=read('Flutter/lib/media_source_dock.dart')
  self.assertLess(k.index('journal?.append(packet)'),k.index('mux?.writeSampleData(tracks[i],b,info)'));self.assertIn('active==null',k);self.assertIn('destination.createNewFile()',k);self.assertIn('AvsEncodedJournal359.read(source',k);self.assertIn('mux?.stop()',k)
  self.assertLess(r.index('await verifyFinalHybrid(destination);',r.index('if(native!=null)')),r.index('await journal.delete()'));self.assertIn('await AndroidLiveRecording.recover',r);self.assertIn('await verifyFinalHybrid(destination);return result',r);self.assertIn('onRecoverRecording:nativeAndroidRecording?recoverLiveRecording:null',m);self.assertIn('元ファイル・復旧用データは保持',m);self.assertIn('onTap:writable&&!playing&&!recording?onRecoverRecording:null',d)
if __name__=='__main__':unittest.main(verbosity=2)
