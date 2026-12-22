"""Source wiring plus real substitute-host test of receipt before batch exit."""
import pathlib, unittest, threading, time, os, json, hashlib
from unittest.mock import patch
import vocal595_reference as fixture595
R=pathlib.Path(__file__).resolve().parents[1]
class Vocal598(unittest.TestCase):
 def test_partial_receipt_before_host_exit(self):
  fixture=fixture595.Vocal595(methodName='test_three_misses_one_host_then_cache');fixture.setUp();self.addCleanup(fixture.doCleanups)
  cancel=fixture.root/'cancel598';target=fixture.root/'early/phrase-0';errors=[]
  def run():
   try:fixture.render('early',cancel)
   except BaseException as e:errors.append(e)
  with patch.dict(os.environ,{'AVS_TEST_BATCH595':'wait'}):
   t=threading.Thread(target=run);t.start()
   try:
    deadline=time.monotonic()+10;receipt=None
    while time.monotonic()<deadline:
     try:receipt=json.loads((target/'receipt.json').read_text());break
     except (OSError,ValueError):time.sleep(.03)
    self.assertIsNotNone(receipt);self.assertTrue(t.is_alive());self.assertEqual(receipt['wav']['sha256'],hashlib.sha256((target/'singing.wav').read_bytes()).hexdigest());self.assertFalse((fixture.root/'early/phrase-1/receipt.json').exists())
   finally:cancel.touch();t.join(12)
  self.assertFalse(t.is_alive());self.assertEqual(len(errors),1);self.assertIsInstance(errors[0],InterruptedError)
 def test_transient_preview_is_scoped(self):
  q=(R/'Flutter/lib/vocal_queue586.dart').read_text();m=(R/'Flutter/lib/midi_docks.dart').read_text();r=(R/'Flutter/lib/daw_runtime.dart').read_text();a=(R/'Flutter/lib/vocal_audition598.dart').read_text()
  for text in ['_active598==key','vocalKey586(t)==key','_clearPreview598();_observe','s.transport.running||s.transport.monitoring']:self.assertIn(text,q)
  self.assertIn('value.key!=key',m);self.assertIn('compact598:true',m);self.assertIn('readVocalReceipt603',r);self.assertIn('info[\'sha256\']!=sha256.convert(data)',a);self.assertNotIn('set_midi_plugin_render',a);self.assertIn('await waitForCommit()',r)
 def test_priority_mobile_and_no_full_header_copy(self):
  r=(R/'Flutter/lib/daw_runtime.dart').read_text();p=(R/'Flutter/lib/vocal_openutau587.dart').read_text();v=(R/'Flutter/lib/voice_score295.dart').read_text()
  self.assertIn('onSegment599:previewSegment599,priorityTick596:priorityTick596,onPhrase598:previewPhrase598);}',r);self.assertIn('for(final part in renderOrder)',p);self.assertIn('wave.setRange(44+a*4,44+a*4+n,raw,pcm.offset)',p);self.assertIn('expected=_voiceScoreHeader598(pcm.length)',v)
if __name__=='__main__':unittest.main()
