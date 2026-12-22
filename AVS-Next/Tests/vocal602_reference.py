"""Source contract checks, not a substitute for Flutter/Rust runtime tests."""
import pathlib,unittest
R=pathlib.Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text(encoding='utf8')
class Vocal602(unittest.TestCase):
 def test_startup_and_steady_state(self):
  a=read('Flutter/lib/audio_preview.dart');b=read('Flutter/lib/pcm_buffer_budget.dart')
  self.assertIn('startupFrames=3*blockFrames',b);self.assertIn('targetFrames=8192',b)
  self.assertIn('targetFrames:plain?PcmBufferBudget.startupFrames:null',a)
  self.assertIn('_budget.canPullTo(targetFrames??_budget.limitFrames)',a)
  self.assertLess(a.index('await _fill(targetFrames:'),a.index('_voice=_engine.play'))
  self.assertIn('pcm-startup602-last.txt',a)
 def test_verified_cache_and_export(self):
  w=read('Core/avs_core/src/wave.rs');d=read('Flutter/lib/daw_runtime.dart');c=read('Core/avs_core/src/lib.rs')
  s=w[w.index('fn preview_plugin_wave602'):w.index('pub(crate) fn warm_plugin_preview602')]
  self.assertLess(s.index('hash_bytes(&bytes)'),s.index('cached_plugin_pcm602('))
  self.assertIn('if live{preview_plugin_wave602(&render,limit)?}else{plugin_render_wave(&render,limit)?}',w)
  self.assertIn('entry.1.len()<=limit',w);self.assertIn('PREVIEW_PLUGIN_CACHE602:usize=32*1024*1024',w)
  self.assertIn('warm_preview602:bool',c);self.assertIn("'warm_preview602':true",d)
 def test_receipt_poll_async_and_bounded(self):
  d=read('Flutter/lib/daw_runtime.dart');s=d[d.index('Future<void> scan602'):d.index('checkTarget();\n     for(var i=0;i<missing.length;i++)')]
  self.assertIn('await File(',s);self.assertNotIn('existsSync()',s);self.assertIn('milliseconds:150',s)
  self.assertIn('if(reading602==null)',s);self.assertIn('await reading602',s);self.assertIn('publishSegment599(offset,audio)',s)
  self.assertIn('identical(raw,recentRaw602)',d)
if __name__=='__main__':unittest.main()
