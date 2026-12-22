"""Host wiring/build policy only: no Android or Apple SDK and no mobile rendering."""
import importlib.util, tempfile, unittest
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class MobileWeb373(unittest.TestCase):
 def test_android_runner(self):
  spec=importlib.util.spec_from_file_location('adapter373',R/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
  with tempfile.TemporaryDirectory() as t:
   app=Path(t);k=app/'android/app/src/main/kotlin/com/avs/MainActivity.kt';k.parent.mkdir(parents=True);k.write_text('package com.avs\n\nclass MainActivity : FlutterActivity() {}\n')
   a.install_studio_adjacent(app);first=k.read_text();a.install_studio_adjacent(app);self.assertEqual(k.read_text(),first)
   self.assertEqual(first.count('webCapture373 = AvsWebCapture373('),1);self.assertEqual(first.count('webCapture373?.dispose()'),1)
   self.assertEqual(k.with_name('AvsWebCapture373.kt').read_text(),'package com.avs\n'+read('Adapters/Android/AvsWebCapture373.kt'))
   old=first.replace('    private var webCapture373: AvsWebCapture373? = null\n','').replace('        webCapture373?.dispose(); webCapture373 = null\n','').replace('        webCapture373 = AvsWebCapture373(this, flutterEngine.dartExecutor.binaryMessenger)\n','');k.write_text(old);a.install_studio_adjacent(app);self.assertEqual(k.read_text(),first)
 def test_platform_security_and_limits(self):
  k=read('Adapters/Android/AvsWebCapture373.kt');i=read('Adapters/Apple/avs_native/ios/Classes/AvsWebCapture373.m');pod=read('Adapters/Apple/avs_native/ios/avs_native.podspec');b=read('Tools/adapter_support.py')
  for x in ['allowFileAccess = false','allowContentAccess = false','MIXED_CONTENT_NEVER_ALLOW','mediaPlaybackRequiresUserGesture = true','handler.cancel()','request.deny()','setDownloadListener','setAcceptThirdPartyCookies(view, false)','onRenderProcessGone','4*1024*1024','s.view.draw(Canvas(s.bitmap))','s.bitmap.recycle()','check(current == null)']:self.assertIn(x,k)
  self.assertNotIn('addJavascriptInterface(',k);self.assertNotIn('handler.proceed()',k)
  for x in ['nonPersistentDataStore','WKAudiovisualMediaTypeAll','NSURLSessionAuthChallengePerformDefaultHandling','WKPermissionDecisionDeny','WKNavigationResponsePolicyCancel','takeSnapshotWithConfiguration','generation!=self.generation','4*1024*1024','dispatch_get_main_queue()','if(current373)return 0','s.view=nil']:self.assertIn(x,i)
  for suffix in ('start','poll','stop'):
   name='avs_apple_web373_'+suffix;self.assertIn(name,i);self.assertIn('-Wl,-u,_'+name,pod);self.assertIn(name,read('Flutter/lib/platform/mobile_web_capture.dart'))
  self.assertIn("'WebKit'",pod);self.assertIn("'_avs_apple_web373_'+n",b)
 def test_shared_source(self):
  w=read('Flutter/lib/platform/web_capture_adapter.dart');m=read('Flutter/lib/platform/mobile_web_capture.dart');c=read('Flutter/lib/live_capture.dart');ui=read('Flutter/lib/main.dart');d=read('Flutter/lib/media_source_dock.dart')
  for x in ['Platform.isAndroid||Platform.isIOS','avs.capture.web373','_capacity=4*1024*1024','_closed','calloc.free(buffer)']:self.assertIn(x,m)
  for x in ['if(mobileWebCapturePlatform)','await mobile.start','await mobile.frame()','rawStraightRgba','width!=768','height!=432','await mobile.close()']:self.assertIn(x,w)
  for x in ['!s.closed&&frame!=null','s.pipe.publish(frame,pts)','Duration(milliseconds:100)','mobileWebCapturePlatform?20:8','stopMobileWeb','watchdog?.cancel()']:
   self.assertIn(x,c)
  self.assertIn('AppLifecycleState.paused)capture.stopMobileWeb()',ui);self.assertIn('端末WebView',d)
  command=ui.split("'op':'add_web_source'",1)[1].split('});',1)[0];self.assertNotIn('url',command);self.assertNotIn('address',command)
if __name__=='__main__':unittest.main(verbosity=2)
