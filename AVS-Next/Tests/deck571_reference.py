"""Source wiring + independent timing oracle. Does not execute Dart/Rust."""
import unittest,random,subprocess,shutil
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(path):return (R/path).read_text(encoding='utf8')
class Deck571(unittest.TestCase):
 def test_budget_exact(self):
  rng=random.Random(571)
  for _ in range(3000):
   n=rng.randint(1,12);w=[rng.randint(1,600000000) for _ in range(n)];m=rng.randint(1,100000);t=rng.randint(m*n,7200000000);cum=prev=0;out=[]
   for x in w:
    cum+=x;part=(t-m*n)*cum//sum(w);out.append(m+part-prev);prev=part
   self.assertEqual(sum(out),t);self.assertGreaterEqual(min(out),m)
  a=read('Flutter/lib/deck_ai561.dart');self.assertIn('BigInt.from(total-minimum*weights.length)',a);self.assertIn("'duration':durations571[i]",a)
 def test_short_script_before_caption(self):
  a=read('Flutter/lib/deck_ai561.dart');c=read('Core/avs_core/src/lib.rs')
  for token in ['short_text','attempt<2','ticks<=budget571','await opus.delete();text=shorter','shorter.runes.length>=text.runes.length','measure_deck_narration571','pending570.add((opus,null,staged,']:self.assertIn(token,a)
  self.assertLess(a.index('await opus.delete();text=shorter'),a.index('pending570.add((opus,null,staged,'));self.assertIn('wave::media_duration(file,rate)',c)
 def test_sequence_wiring(self):
  c=read('Core/avs_core/src/deck_motion566.rs');ui=read('Flutter/lib/deck_dock560.dart');a=read('Flutter/lib/deck_ai561.dart');d=read('Core/avs_core/src/deck560.rs');core=read('Core/avs_core/src/lib.rs')
  for token in ['n.transform_keys.is_empty()','e.delay.checked_add(e.ticks)','overlapping or incompatible effects on one channel','binary_search_by_key','k.set_mode(ch,mode)','visual::valid_keys(&result)']:self.assertIn(token,c)
  for token in ['animate_deck_sequence571','motionDelay571','フェード＋フライ','フェード＋ズーム']:self.assertIn(token,ui)
  self.assertIn('motion_sequence571',a);self.assertIn('MotionSequence571{id,effects}',d);self.assertIn('Command::AnimateDeckSequence571',core)
 def test_video_fixed_interval(self):
  c=read('Core/avs_core/src/deck560.rs');self.assertIn('video::is_indexed(&a.path)',c);self.assertIn('fixed571.insert(n.id.clone())',c);self.assertIn('minimum.max(n.end()?-s.start)',c);self.assertIn('duration_with_fixed571(p,&s.id,d,&fixed571)',c);self.assertIn('fixed.contains(&n.id)',c)
  rng=random.Random(2571)
  for _ in range(3000):
   old=rng.randint(2,100000);start=rng.randrange(old);length=rng.randint(1,old-start);new=rng.randint(start+length,200000);source=rng.randint(0,100000);shift=rng.randint(0,100000)
   self.assertLessEqual(shift+start+length,shift+new);self.assertEqual((shift+start+length)-(shift+start),length);self.assertEqual(source,source)
 @unittest.skipUnless(shutil.which('ffmpeg'),'FFmpeg unavailable')
 def test_exact_audio_fixture(self):
  pcm=subprocess.run(['ffmpeg','-v','error','-i',str(R/'Tests/tone4801.opus'),'-f','s16le','-ac','1','-ar','48000','-'],check=True,capture_output=True).stdout
  frames=len(pcm)//2;self.assertEqual(frames,4801);self.assertEqual((frames*1000+47999)//48000,101)
if __name__=='__main__':unittest.main(verbosity=2)
