"""Host wiring and Gradle patch tests; no Android SDK or real WebView."""
import importlib.util,tempfile,unittest
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class AndroidWebAudio375(unittest.TestCase):
 def test_gradle(self):
  spec=importlib.util.spec_from_file_location('adapter375',R/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
  for suffix in ('.kts',''):
   with tempfile.TemporaryDirectory() as t:
    app=Path(t);p=app/'android/app'/('build.gradle'+suffix);p.parent.mkdir(parents=True);p.write_text('plugins {}\n')
    a.enable_web_audio375(app);first=p.read_text();a.enable_web_audio375(app);self.assertEqual(first,p.read_text());self.assertEqual(first.count('androidx.webkit:webkit:1.11.0'),1)
    self.assertIn('implementation("' if suffix else 'implementation "',first)
  self.assertIn('enable_web_audio375(ctx.app)',read('Adapters/Android/build_adapter.py'))
 def test_native_boundary(self):
  k=read('Adapters/Android/AvsWebCapture373.kt');d=read('Flutter/lib/platform/mobile_web_capture.dart');w=read('Flutter/lib/platform/web_capture_adapter.dart')
  for x in ['WebViewFeature.isFeatureSupported(WebViewFeature.MUTE_AUDIO)','WebViewCompat.setAudioMuted(view, true)','WebViewCompat.isAudioMuted(view)','s.generation++','generation != s.generation','current !== s','!s.audioBusy','value.length !in 2..32768','s.audioInvalidated = true','evaluateJavascript']:
   self.assertIn(x,k)
  self.assertLess(k.index('WebViewCompat.setAudioMuted(view, true)'),k.index('mediaPlaybackRequiresUserGesture = false'));self.assertLess(k.index('mediaPlaybackRequiresUserGesture = false'),k.index('view.loadUrl(address)'))
  self.assertNotIn('addJavascriptInterface(',k);self.assertIn('if(audio)throw UnsupportedError',d);self.assertIn("timeout(const Duration(seconds:3))",d);self.assertIn('reply.length>32768',d)
  for x in ['Platform.isMacOS||Platform.isAndroid','transparent:transparent,audio:audio','await mobile.audio()','_decodeAudio(value)','rows.length>6','pcm.length!=3840']:
   self.assertIn(x,w)
  self.assertIn('webAudio=false',read('Flutter/lib/main.dart'))
  self.assertIn("typeof HTMLMediaElement.prototype.captureStream !== 'function'",read('Flutter/lib/platform/web_audio374.dart'))
if __name__=='__main__':unittest.main(verbosity=2)
