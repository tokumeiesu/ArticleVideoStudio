"""Source wiring + independent absolute-clock chunk reference; not Dart execution."""
from pathlib import Path
import random, unittest, struct
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class Vocal586(unittest.TestCase):
 def test_workspace_queue(self):
  main=read('Flutter/lib/main.dart');q=read('Flutter/lib/vocal_queue586.dart');m=read('Flutter/lib/midi_docks.dart')
  self.assertIn('child:VocalQueue586(child:Scaffold',main);self.assertIn("for(final n in s.items('nodes'))",q);self.assertIn('_attempted.add(key);_running=true',q);self.assertIn('_epoch!=epoch',q);self.assertIn('_scheduled==key',q);self.assertNotIn('歌唱音源を再生成',m);self.assertNotIn('Timer? vocalTimer585',m);self.assertNotIn('scheduleVocal585(t);\n   track',m)
 def test_publication_identity(self):
  s=read('Flutter/lib/daw_runtime.dart').split('Future<void> renderVocalInstrument585(')[1]
  for v in ["latest.raster?.controls.projectEpoch==epoch","a?['id']==asset['id']","a?['path']==asset['path']","a?['legacy']?['midi_voice_provider']==provider","await waitForCommit()","'expected_revision':latest.snapshot['revision']","checkTarget"]:self.assertIn(v,s)
  self.assertNotIn('focusGeneration==',s);self.assertNotIn("latest.snapshot['revision']==revision",s)
 def test_stereo_and_chunks(self):
  s=read('Flutter/lib/daw_runtime.dart');q=read('Flutter/lib/vocal_segments586.dart')
  self.assertIn('forceStereo:true',s);self.assertIn('b.setInt16(46+i*4,sample',s);self.assertEqual(s.count('await renderVocalSegments586(parts'),2);self.assertIn('verifyVoiceScoreWave(p.score,bytes)',q);self.assertIn('wave.setRange(start,start+p.score.ticks*50,bytes,44)',q)
  self.assertLess((160+.05)*48000*2*4,64*1024*1024)
 def test_reference_segments(self):
  rng=random.Random(586)
  for _ in range(2000):
   rows=[];end=0
   for i in range(rng.randrange(1,500)):
    a=end+rng.randrange(0,180);b=a+rng.randrange(39,480)
    if b>153600:break
    rows.append((a,b));end=b
   parts=[];part=[]
   for a,b in rows:
    if part and (len(part)==128 or b-part[0][0]>28800 or a-part[-1][1]>=240):parts.append(part);part=[]
    part.append((a,b))
   if part:parts.append(part)
   restored=[]
   for p in parts:
    offset=p[0][0];local=[(a-offset,b-offset) for a,b in p];self.assertLessEqual(len(local),128);self.assertLessEqual(local[-1][1],28800);restored.extend((a+offset,b+offset) for a,b in local)
   self.assertEqual(restored,rows)
if __name__=='__main__':unittest.main(verbosity=2)
