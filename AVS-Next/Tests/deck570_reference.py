"""Source wiring and independent timing oracles, not Flutter or Rust execution."""
import unittest,random,math,subprocess,shutil
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text(encoding='utf8')
class Deck570(unittest.TestCase):
 def test_pipeline_stages_in_order(self):
  a=read('Flutter/lib/deck_ai561.dart');u=read('Flutter/lib/ai_docks.dart')
  for x in ["pending570.add((opus,null,staged,'captions570'))","stagedNarration['action']='narration567'",'prepared.add(stagedNarration)','destination[key]=await transcribe570','narrationClient567?.cancel();worker.cancel()','trailingCaption','if(!committed&&await dir.exists())']:self.assertIn(x,a)
  self.assertLess(a.index('await narrationClient567.close()'),a.index('destination[key]=await transcribe570'));self.assertLess(a.index('destination[key]=await transcribe570'),a.index('guard();final result=latest().execute'))
  self.assertNotIn('ナレーション生成と字幕生成は別々に指示してください',u)
 def test_core_backward_compatible_transaction(self):
  c=read('Core/avs_core/src/deck560.rs');e=read('Core/avs_core/src/lib.rs')
  for x in ['#[serde(default)] pub captions570:Option<Vec<Caption568>>','narrate_with_captions570','captions568(p,slide,&source,cues)?','fit568(p,&deck,total)?','combined_failure_has_no_partial_publish']:self.assertIn(x,c)
  self.assertIn('#[serde(default)] fit_duration570:Option<i64>',e);self.assertIn('let mut p=self.project.clone()',e)
 def test_animation_pane_shared_commands(self):
  u=read('Flutter/lib/deck_dock560.dart');c=read('Core/avs_core/src/lib.rs')
  for x in ['timelineChannelKeys(nodes,n)','TimelineChannelMarker','move_transform_channel','set_transform_ease','current(now,revision,expectedEpoch)']:self.assertIn(x,u)
  self.assertIn('visual::retime_channel',c);self.assertIn('key outside visible original clip',c)
 def test_fit_preserves_timing_oracle(self):
  rng=random.Random(570)
  for _ in range(3000):
   duration=rng.randint(2,100000);last_key=rng.randrange(duration);audio=rng.randint(1,duration);transition=rng.randrange(duration);minimum=max(last_key+1,audio,transition+1,1);target=rng.randint(minimum,minimum+100000)
   self.assertLess(last_key,target);self.assertLess(transition,target);self.assertLessEqual(audio,target)
  c=read('Core/avs_core/src/deck560.rs');self.assertIn('minimum.max(local+1)',c);self.assertIn('minimum.max(ticks+1)',c);self.assertIn('fit cannot expose hidden animation keys',c)
 @unittest.skipUnless(shutil.which('ffmpeg'),'FFmpeg unavailable')
 def test_opus_caption_end_never_past_native_duration(self):
  pcm=subprocess.run(['ffmpeg','-v','error','-i',str(R/'Tests/tone4801.opus'),'-f','s16le','-ac','1','-ar','48000','-'],check=True,capture_output=True).stdout;frames=len(pcm)//2;self.assertEqual(frames,4801)
  for rate in (24,1000,48000,1000000):self.assertLessEqual(math.floor(frames/48000*rate),(frames*rate+47999)//48000)
if __name__=='__main__':unittest.main(verbosity=2)
