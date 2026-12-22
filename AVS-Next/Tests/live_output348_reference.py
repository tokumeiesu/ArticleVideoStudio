"""Host reference: rational output timestamps, bounded late-slot policy, wiring.
Not a Dart or GPU runtime test."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Output(unittest.TestCase):
 def test_rational_pts(self):
  r=random.Random(348)
  for _ in range(10000):
   rate=r.choice([24,25,30,50,60,48000]);n=r.randrange(0,rate*60);size=r.randrange(1,1025)
   a=n*1000000//rate;b=(n+size)*1000000//rate
   self.assertGreater(b,a);self.assertLess(abs((b-a)*rate-size*1000000),rate)
  ends=[0];n=0
  while n<96000:
   n+=min(1024,96000-n);ends.append(n*1000000//48000)
  self.assertEqual((len(ends)-1,ends[-1]),(94,2000000))
 def test_skip_policy(self):
  r=random.Random(348)
  for _ in range(10000):
   fps=r.choice([24,25,30,50,60]);total=2*fps;i=sent=dropped=now=0;last=-1
   while i<total:
    now=max(now,i*1000000//fps);due=min(total,max(i,now*fps//1000000));dropped+=due-i;i=due
    if i==total:break
    self.assertGreater(i,last);last=i;sent+=1;i+=1;now+=r.randrange(0,150000)
   self.assertEqual(sent+dropped,total)
 def test_wiring(self):
  def read(name):return (ROOT/'Flutter/lib'/name).read_text()
  o,g,a,m,d=map(read,['live_output.dart','gpu_frame.dart','audio_preview.dart','main.dart','media_source_dock.dart'])
  for s in ['Stopwatch()..start()', 'Future.wait<void>([branch(video),branch(audio)])','await videoSink(', 'await audioSink(', 'dropped+=due-index', 'audioFrames+=n', '250000', 'await pcm.close();','gpu.close();','PreviewGeometry.sourceSize(v)==null','rate*seconds','if(p.ptsUs!=audioEnd)']:
   self.assertIn(s,o)
  self.assertIn('final result=await _render(spec.request,width,height)',g)
  self.assertIn('await _producer.open(project,0,duration,false)',a)
  self.assertIn('await _producer.pull(null,effects:const {})',a)
  self.assertIn('await transport.stopAndDrain()',m);self.assertIn('state[\'composite_preview\']??state[\'preview\']',m);self.assertIn('liveCaptureEpoch==epoch',m);self.assertIn('onOutputProbe:testLiveOutput',m)
  self.assertIn('リアルタイム出力検査（2秒）',d)
  self.assertNotIn('Process.start',o);self.assertNotIn('seekCore',o);self.assertNotIn('SoLoud',o)
if __name__=='__main__':unittest.main()
