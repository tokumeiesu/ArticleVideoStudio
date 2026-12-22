"""Source integration and independent phrase/PCM reference, not Flutter execution."""
import unittest, random, struct
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class Vocal587(unittest.TestCase):
 def test_wiring(self):
  s=read('Flutter/lib/daw_runtime.dart');self.assertEqual(s.count('renderOpenUtauParts587(ouParts'),2);self.assertIn('openUtauMidi587(part)',s);self.assertIn('mobileOpenUtauPlan(p)',s);self.assertIn('await waitForCommit()',s);self.assertIn('await finishVocalAudio594(wav,seconds,file.path)',s);self.assertNotIn('Isolate.run(()=>vocalPeaks587(padded))',s)
  m=read('Flutter/lib/midi_docks.dart');self.assertIn('IgnorePointer(child:VocalWaveOverlay597',m);self.assertIn('clock.tickAt(i*wave.step)',m);self.assertIn('ValueKey((path,hash))',m)
 def test_limits_and_cache(self):
  s=read('Flutter/lib/vocal_openutau587.dart');self.assertIn('group.length>=48',s);self.assertIn('n.length>7680',s);self.assertIn('identity,config,s.ticks',s);self.assertIn('while(_bytes>maxBytes)',s);self.assertIn('if(pcm.frames+1<count)',s)
 def test_phrase_reference(self):
  rng=random.Random(587)
  for _ in range(2000):
   notes=[];end=0
   for i in range(rng.randrange(1,130)):
    a=end+rng.randrange(0,800);b=a+rng.randrange(39,700)
    if b>153600:break
    notes.append((a,b));end=b
   groups=[];group=[]
   for a,b in notes:
    if group and (b-group[0][0]>24000 or len(group)>=48 or a-group[-1][1]>=240):groups.append(group);group=[]
    group.append((a,b))
   if group:groups.append(group)
   self.assertEqual([v for g in groups for v in g],notes)
   for g in groups:
    self.assertLessEqual(g[-1][1]-g[0][0],24000);self.assertLessEqual(len(g),48)
    self.assertLessEqual(len(g)+sum((b[0]-a[1]+7679)//7680 for a,b in zip(g,g[1:])),128)
 def test_absolute_sample_reference(self):
  rng=random.Random(588)
  for _ in range(2000):
   a=rng.randrange(153000);n=rng.randrange(39,500);frame=lambda t:(t*44100+480)//960
   self.assertLessEqual(abs((frame(a+n)-frame(a))-frame(n)),1)
if __name__=='__main__':unittest.main(verbosity=2)
