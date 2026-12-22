"""Source contract only; actual native/Flutter tests are in wave.rs and project_transport_test.dart."""
import unittest
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text(encoding='utf8')
class Vocal601(unittest.TestCase):
 def test_dart_names_and_fallback(self):
  s=read('Flutter/lib/project_transport.dart');self.assertEqual(s.count('final live='),1);self.assertIn('final vocalWindow=',s);self.assertIn('continueWithoutAudio601',s);self.assertIn('fallbackEpoch!=_epoch',s)
 def test_individual_source_failure(self):
  s=read('Core/avs_core/src/wave.rs');self.assertIn('if !live&&audible{return Err(e)}',s);self.assertIn('failed.insert(cache_key.clone());continue',s);self.assertIn('bad_midi_and_pcm_do_not_block_good_clip_or_mix_controls',s)
 def test_worker_and_logging(self):
  s=read('Flutter/lib/audio_preview.dart');self.assertIn('warnings.add',s);self.assertIn('allowMissing601:true',s);self.assertIn('if(args[6]!=true)throw StateError(detail)',s);self.assertIn('pcm-preview-last.txt',s);self.assertIn('pcm-failure-last.txt',s);self.assertIn('midi_render_recovery601',read('Core/avs_core/src/lib.rs'))
if __name__=='__main__':unittest.main()
