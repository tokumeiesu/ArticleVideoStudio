"""Host reference and wiring. Native mixer tests require cargo; Android service requires SDK."""
import unittest, random, collections, importlib.util, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class CaptureAudio(unittest.TestCase):
 def test_ring_reference(self):
  rng=random.Random(341);ring=collections.deque(maxlen=5760);end=0;cursor=[None,None]
  for _ in range(10000):
   if rng.random()<.6:
    n=rng.randrange(1,961);ring.extend(range(end,end+n));end+=n
   else:
    i=rng.randrange(2);old=end-len(ring);pos=max(old,min(end,cursor[i] if cursor[i] is not None else old));n=min(end-pos,rng.randrange(1,4097));actual=list(ring)[pos-old:pos-old+n];self.assertEqual(actual,list(range(pos,pos+n)));cursor[i]=pos+n
   self.assertLessEqual(len(ring),5760)
 def test_wiring(self):
  def read(p):return (ROOT/p).read_text()
  for p,terms in {
   'Core/avs_core/src/live_capture.rs':['PCM_CAP:usize=5760','s.token==token','pts<=p','Duration::from_millis(500)','pub fn push_pcm','PcmReader'],
   'Core/avs_core/src/wave.rs':['if from<to&&live','live_clips.iter_mut()','c.reader.add','fx.process(block)','lane.advance()'],
   'Flutter/lib/live_capture.dart':['avs_next_capture_push_pcm','s.audioPoll=Timer.periodic','audioPoll?.cancel()','_activeAudioIds.remove(id)'],
   'Flutter/lib/project_transport.dart':['capturePathAudioActive','live.contains(n[\'asset\'])'],
   'Flutter/lib/audio_preview.dart':['_budget.limitFrames=4096','ライブ音声付きプロジェクトのオフラインFX出力は未対応'],
   'Adapters/Android/AvsScreenCapture340.kt':['requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO)','excludeUid(ownUid)','setAudioPlaybackCaptureConfig(config)','AudioRecord.READ_BLOCKING','playback?.close()','if (request.getBooleanExtra("audio", false)'],
   'Adapters/Apple/avs_native/ios/avs_native.podspec':['_avs_next_capture_push_pcm'],
   'Adapters/Apple/avs_native/macos/avs_native.podspec':['_avs_next_capture_push_pcm'],
  }.items():
   for t in terms:self.assertIn(t,read(p),p)
 def test_existing_runner_update(self):
  spec=importlib.util.spec_from_file_location('adapter341',ROOT/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
  with tempfile.TemporaryDirectory() as temp:
   main=Path(temp)/'android/app/src/main';k=main/'kotlin/com/avs/MainActivity.kt';k.parent.mkdir(parents=True);k.write_text('package com.avs\n\nclass MainActivity : FlutterActivity() {}\n')
   a.install_studio_adjacent(Path(temp));first=k.read_text();self.assertIn('capture?.permissionResult',first);self.assertTrue(k.with_name('AvsCapturePcmQueue341.kt').exists());a.install_studio_adjacent(Path(temp));self.assertEqual(first,k.read_text())
   old=first.replace('    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {\n        if (capture?.permissionResult(requestCode, grantResults) != true) super.onRequestPermissionsResult(requestCode, permissions, grantResults)\n    }\n','');k.write_text(old);a.install_studio_adjacent(Path(temp));self.assertEqual(first,k.read_text())
if __name__=='__main__':unittest.main()
