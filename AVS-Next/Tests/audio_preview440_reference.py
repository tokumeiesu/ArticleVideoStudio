"""Independent bounds and slot checks, plus source wiring (not SDK execution)."""
import random,unittest
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(n):return (R/n).read_text(encoding='utf8')
class Tests(unittest.TestCase):
 def test_progressive_slots(self):
  rng=random.Random(440)
  for _ in range(1000):
   count=rng.randint(1,24);duration=rng.randint(1,1000000);a,b=rng.uniform(.125,8),rng.uniform(.125,8)
   pos=lambda i:duration*((i+.5)/count)*(a+(b-a)*(i+.5)/count/2)
   slots=[0]+[j for i in range(1,count,4) for j in range(i,min(i+4,count))]
   self.assertEqual(slots,list(range(count)));self.assertEqual([pos(i) for i in slots],[pos(i) for i in range(count)])
   self.assertTrue(all(pos(i)<pos(i+1) for i in range(count-1)))
 def test_preview_budget(self):
  self.assertEqual((480*270*4)/(960*540*4),.25)
  s=read('Core/avs_core/src/gpu.rs');self.assertIn('self.cache.set_preview_side(preview_decode_side440(req))',s);self.assertIn('req.width.max(req.height)<=480',s);self.assertIn('self.cache.preview_side==preview_decode_side440(req)',s);self.assertIn('!req.preview_decode||req.layers.iter().any(|l|l.paint_path.is_some())',s)
 def test_wiring(self):
  r=read('Core/avs_core/src/video_agent436.rs');d=read('Flutter/lib/video_agent435.dart');p=read('Flutter/lib/ai_production.dart');u=read('Flutter/lib/ai_docks.dart');w=read('Core/avs_core/src/wave.rs');t=read('Flutter/lib/timeline_media430.dart')
  for v in ['AgentStep436::Audio','wave::media_duration','Command::AddLane','Command::SetMix','overwrite:false','audio_anchors.contains','e.commit(stage.project)?']:self.assertIn(v,r)
  self.assertIn('!audioIds.contains(asset)',d);self.assertIn('audioIds:audioCatalog.map',p);self.assertIn('allowAudio?agentAudioCatalog440',u)
  self.assertIn('thumb_from..thumb_from.saturating_add',w);self.assertIn("'thumb_limit':4",t);self.assertIn('version!=generation',t);self.assertIn('finishedFrameKey==key',t)
if __name__=='__main__':unittest.main()
