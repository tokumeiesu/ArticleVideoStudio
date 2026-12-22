"""Source contracts and platform path reference (not native/Dart execution)."""
from pathlib import Path, PureWindowsPath, PurePosixPath
import unittest
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text(encoding='utf-8')
class Vocal603(unittest.TestCase):
 def test_cleanup_before_publication(self):
  d=read('Flutter/lib/daw_runtime.dart');s=d[d.index('Future<void> cleanupVocalOutput603'):]
  self.assertIn("{'render.opus','vocal-receipt.json'}.contains(item.uri.pathSegments.last)",s)
  self.assertLess(s.index('await cleanupVocalOutput603(dir)'),s.index("latest.execute({'op':'set_midi_plugin_render'"))
  self.assertNotIn('item.path!=opus',s)
  for path in [r'C:\AVS\assets\vocal\render.opus','C:/AVS/assets/vocal/render.opus']:
   self.assertEqual(PureWindowsPath(path).name,'render.opus')
  self.assertEqual(PurePosixPath('/data/assets/vocal/render.opus').name,'render.opus')
 def test_repair_and_immediate_queue(self):
  q=read('Flutter/lib/vocal_queue586.dart');a=read('Flutter/lib/audio_preview.dart');m=read('Flutter/lib/main.dart')
  self.assertIn('Timer(Duration.zero',q);self.assertNotIn('milliseconds:900',q)
  self.assertIn('_attempted.remove(key)',q);self.assertIn("'op':'set_midi_plugin_render','id':latest.id",q)
  self.assertIn("matches(b['path'],b['audio_sha256']",q);self.assertIn('vocalRepairEpoch603++',m);self.assertIn('reason603',a)
  self.assertIn('_services.jobs.cancel(vocalJob586)',q)
 def test_partial_cache_and_rest(self):
  d=read('Flutter/lib/daw_runtime.dart');s=read('Flutter/lib/vocal_openutau587.dart');v=read('Flutter/lib/vocal_segments586.dart')
  self.assertIn('openUtauCache587.put(missingKeys602[i],receipt.raw)',d);self.assertIn('n.start-previous>=240',s);self.assertIn('a-absoluteEnd>=240',v)
  self.assertIn('Uint8List.sublistView(padded,44).any',d)
if __name__=='__main__':unittest.main()
