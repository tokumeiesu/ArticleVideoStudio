"""Build adapter and native transport wiring checks, not an Android device test."""
import importlib.util, tempfile, unittest, xml.etree.ElementTree as ET
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class AndroidCapture(unittest.TestCase):
 def test_manifest_and_runner(self):
  spec=importlib.util.spec_from_file_location('adapter340',ROOT/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
  with tempfile.TemporaryDirectory() as t:
   app=Path(t);main=app/'android/app/src/main';main.mkdir(parents=True);m=main/'AndroidManifest.xml';m.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android"><application/></manifest>');k=main/'kotlin/com/avs/MainActivity.kt';k.parent.mkdir(parents=True);k.write_text('package com.avs\n\nclass MainActivity : FlutterActivity() {}\n')
   a.enable_local_speech(app);a.enable_local_speech(app);a.install_studio_adjacent(app);first=k.read_text();a.install_studio_adjacent(app);self.assertEqual(first,k.read_text())
   ns='{http://schemas.android.com/apk/res/android}';root=ET.parse(m).getroot();permissions=[p.get(ns+'name') for p in root.findall('uses-permission')];self.assertEqual(permissions.count('android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION'),1);self.assertEqual(permissions.count('android.permission.FOREGROUND_SERVICE'),1)
   service=root.find('application/service');self.assertEqual(service.get(ns+'exported'),'false');self.assertEqual(service.get(ns+'foregroundServiceType'),'mediaProjection')
   self.assertIn('capture?.activityResult',first);self.assertIn('capture?.dispose()',first);self.assertIn('capture = AvsScreenCapture340',first);self.assertTrue(k.with_name('AvsScreenCapture340.kt').is_file());self.assertTrue(k.with_name('AvsCapturePixels340.kt').is_file())
   # Existing generated runner upgrades without a full regeneration.
   source=first.replace('    private var capture: AvsScreenCapture340? = null\n    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {\n        if (capture?.activityResult(requestCode, resultCode, data) != true) super.onActivityResult(requestCode, resultCode, data)\n    }\n','').replace('        capture?.dispose(); capture = null\n','').replace('        capture = AvsScreenCapture340(this, flutterEngine.dartExecutor.binaryMessenger)\n','');k.write_text(source);a.install_studio_adjacent(app);self.assertEqual(k.read_text(),first)
 def test_permission_and_lifetime(self):
  s=(ROOT/'Adapters/Android/AvsScreenCapture340.kt').read_text()
  self.assertLess(s.index('startForeground(340'),s.index('.getMediaProjection(request.'));self.assertLess(s.index('p.registerCallback(cb, main)'),s.index('p.createVirtualDisplay('));self.assertEqual(s.count('p.createVirtualDisplay('),1)
  for t in ['createScreenCaptureIntent()','code != Activity.RESULT_OK','p.result ?: return true','START_NOT_STICKY','override fun onStop()','onCapturedContentResize','d.resize(new.width,new.height,density)','d.surface = new.surface','acquireLatestImage()','AvsCapturePixels340.rgba','clear(id); cleanup()','active != id','beginFrames(id)','video.publish(generation, bytes)','return video.take()']:
   self.assertIn(t,s)
 def test_shared_wiring(self):
  ui=(ROOT/'Flutter/lib/live_capture.dart').read_text();adapter=(ROOT/'Flutter/lib/platform/capture_adapter.dart').read_text()
  for t in ['nativeScreenCapture=>Platform.isAndroid','avs.capture.screen','startNativeScreenCapture','pollNativeScreenCapture','stopNativeScreenCapture']:self.assertIn(t,adapter)
  for t in ['s.nativeId=nativeId','s.closed||s.polling','!s.closed&&frame!=null','s.nativePoll=Timer.periodic','nativePoll?.cancel()','stopNativeScreenCapture(id)','s.pipe.publish(frame,pts)','nativeScreenCapture&&anyActive']:self.assertIn(t,ui)
if __name__=='__main__':unittest.main()
