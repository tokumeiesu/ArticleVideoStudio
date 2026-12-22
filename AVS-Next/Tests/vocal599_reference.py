"""Transient singer routing wiring and independent integer timeline reference."""
import math, random, unittest
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(name): return (R/'Flutter/lib'/name).read_text(encoding='utf8')
class Vocal599(unittest.TestCase):
 def test_scope(self):
  s=read('vocal_live599.dart');q=read('vocal_queue586.dart');p=read('project_transport.dart');a=read('audio_preview.dart')
  for marker in ['midi_plugin_render_v1','midi_voice_model592','daw_lane_fx_v1','loop_enabled','source_in','32*1024*1024','_retired=true','_phrases.clear()']:self.assertIn(marker,s)
  self.assertIn('identical(_live599,live)',q);self.assertIn('ProductionStatus.cancelling',q);self.assertIn('vocalLive599?.retire()',p)
  self.assertIn('!repeat&&insert==null&&laneInserts.isEmpty&&busInserts.isEmpty&&instruments.isEmpty',a)
  self.assertIn('vocal.mix(_vocalStart599+_budget.submitted,pcm)',a)
  self.assertIn('vocalLive599:transport.vocalLive599',read('main.dart'))
  self.assertNotIn('set_midi_plugin_render',s)
 def test_receipt_and_offsets(self):
  r=read('daw_runtime.dart');s=read('vocal_openutau587.dart');v=read('vocal_segments586.dart')
  self.assertIn('readVocalReceipt603',r);self.assertIn('read599.contains(i)',r);self.assertIn('publishSegment599(offset,audio)',r);self.assertIn('onSegment599?.call(part,hit)',s);self.assertIn('onSegment599?.call(part,raw)',s);self.assertIn('onSegment599?.call(p,bytes)',v)
  self.assertIn('await waitForCommit()',r)
 def test_integer_phase(self):
  rng=random.Random(599)
  for _ in range(5000):
   rate=rng.choice([1000,480,960,44100,48000]);start=rng.randrange(0,rate*20);source=rng.randrange(0,rate*5);offset=rng.randrange(0,960*20);length=rng.randrange(1,960*5)
   def frame(t):return -((-t*48000)//rate)
   origin=offset*50-frame(source-start);end=origin+length*50
   block=rng.randrange(-1024,1024)+origin;size=1024
   first=max(block,frame(start),origin);last=min(block+size,frame(start+rate*30),end)
   for t in (first,last-1):
    if first<last:
     self.assertTrue(0<=t-block<size);self.assertTrue(0<=t-origin<length*50)
     sr=rng.choice([24000,44100]);sample,remainder=divmod((t-origin)*sr,48000)
     self.assertTrue(0<=sample<=math.ceil(length*sr/960));self.assertTrue(0<=remainder<48000)
   self.assertEqual(frame(source-start),math.ceil((source-start)*48000/rate))
if __name__=='__main__':unittest.main()
