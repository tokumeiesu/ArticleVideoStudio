"""Host checks: independent interval reference and source wiring, not Flutter runtime."""
import unittest, random
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Monitor(unittest.TestCase):
 def test_half_open_reference(self):
  r=random.Random(347)
  for _ in range(10000):
   start=r.randrange(0,1000);duration=r.randrange(1,100);loop=r.choice([True,False]);parents=[(r.randrange(0,1000),r.randrange(1,1000)) for _ in range(r.randrange(4))];tick=r.randrange(0,2000)
   lo=max([start]+[a for a,d in parents]);hi=min([3600000000 if loop else start+duration]+[a+d for a,d in parents])
   self.assertEqual(lo<=tick<hi,tick>=start and (loop or tick<start+duration) and all(a<=tick<a+d for a,d in parents))
 def test_monitor_wiring(self):
  t=(ROOT/'Flutter/lib/project_transport.dart').read_text();m=(ROOT/'Flutter/lib/main.dart').read_text();e=(ROOT/'Flutter/lib/project_edits.dart').read_text();d=(ROOT/'Flutter/lib/media_source_dock.dart').read_text()
  for v in ['timelineEffectiveStart(all,n)<=at&&at<audioPlacementEnd(n)', "'parent':null", "'duration':rate", "'daw_saved_fx':<Json>[]",'await _drain;if(!current())return','active.start(snapshot,0,duration,repeat:true)','_monitorCaptureEpoch!=liveCaptureEpoch','_monitorPaths.any','if(_monitoring)stop();','_monitoring=false;_monitorPaths={}','_closed||_monitoring||_preparing']:
   self.assertIn(v,t)
  monitor=t.split('Future<void> toggleMonitor()')[1].split('Future<void> toggle()')[0];self.assertNotIn('seekCore(',monitor);self.assertNotIn('createAudio()',monitor)
  self.assertIn('createMonitorAudio:()=>AudioPreviewSession()',m);self.assertIn('transport.captureChanged()',m);self.assertEqual(m.count('onMonitor:transport.monitoring||transport.monitorAvailable?transport.toggleMonitor:null'),2)
  self.assertIn('transport.running||transport.monitoring',e);self.assertIn("transport.monitoring&&cmd['op']=='seek'",e);self.assertIn('外部FXなし',d)
 def test_native_reuse(self):
  w=(ROOT/'Core/avs_core/src/wave.rs').read_text();a=(ROOT/'Flutter/lib/audio_preview.dart').read_text()
  for v in ['pub fn open_repeat','BlockMix::prepare(p,0,b,true)','live_clips.iter_mut()','c.reader.add','lane.advance()','graph.add_lane']:
   self.assertIn(v,w)
  self.assertIn('_budget.limitFrames=4096',a);self.assertIn('if(_engine.isInitialized)_engine.deinit()',a)
if __name__=='__main__':unittest.main()
