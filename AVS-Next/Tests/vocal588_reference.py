"""Independent numeric reference and source wiring; not Dart execution."""
import math, random, unittest
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
def estimate(x):
    a=x[:200];mean=sum(a)/200
    if sum((v-mean)**2 for v in a)/200<.000025:return None
    d=[0.0]+[sum((a[j]-x[j+lag])**2 for j in range(200)) for lag in range(1,161)]
    total=0;cm=[1.]
    for lag in range(1,161):
        total+=d[lag];cm.append(d[lag]*lag/total if total>1e-12 else 1.)
    lag=next((i for i in range(7,161) if cm[i]<.15),None)
    if lag is None:return None
    while lag<160 and cm[lag+1]<cm[lag]:lag+=1
    refined=float(lag)
    if 7<lag<160:
        a,b,c=cm[lag-1:lag+2];den=a-2*b+c
        if den>1e-12:refined+=max(-.5,min(.5,.5*(a-c)/den))
    hz=8000/refined
    return 6900+1200*math.log2(hz/440) if 50<=hz<=1150 else None
class Vocal588(unittest.TestCase):
    def test_signal_reference(self):
        rng=random.Random(588)
        for _ in range(120):
            f=rng.uniform(70,1000);phase=rng.random()*6.28
            x=[.4*math.sin(2*math.pi*f*i/8000+phase)+.07*math.sin(4*math.pi*f*i/8000+phase)+rng.uniform(-.01,.01) for i in range(360)]
            actual=estimate(x);self.assertIsNotNone(actual);self.assertLess(abs(actual-(6900+1200*math.log2(f/440))),40)
        self.assertIsNone(estimate([0.]*360));self.assertIsNone(estimate([.3]*360))
        for _ in range(20):self.assertIsNone(estimate([rng.uniform(-.4,.4) for _ in range(360)]))
    def test_mapping(self):
        rng=random.Random(588)
        for _ in range(2000):
            top=rng.randint(24,127);note=rng.randint(30,85);row=22
            y=(top-note+.5)*row
            self.assertEqual(top-math.floor(y/row),note)
            sec=rng.uniform(0,160);ppq=rng.choice([96,480,960]);boundary=rng.uniform(0,160);us1,us2=rng.randrange(250000,1500000),rng.randrange(250000,1500000)
            ticks=min(sec,boundary)*1e6*ppq/us1+max(0,sec-boundary)*1e6*ppq/us2
            at=boundary*1e6*ppq/us1
            back=min(ticks,at)*us1/(1e6*ppq)+max(0,ticks-at)*us2/(1e6*ppq)
            self.assertAlmostEqual(sec,back,places=9)
    def test_wiring(self):
        s=read('Flutter/lib/vocal_wave587.dart');self.assertIn("'pitch588':vocalPitch588(b,rate,frames,step)",s);self.assertIn("raw['source_sha256']!=hash",s);self.assertIn('pitch.length==p.length',s)
        p=read('Flutter/lib/vocal_pitch588.dart');self.assertIn('estimateVocalPitch588(l>=r?left:right,offset)',p);self.assertIn('energy/width<0.000025',p);self.assertIn('diff[lag]<0.15',p)
        m=read('Flutter/lib/midi_docks.dart');self.assertIn('IgnorePointer(child:VocalPitchOverlay588',m);self.assertIn('if(cents==null){previous=null;prior=null;continue;}',m);self.assertIn('clock.tickAt(seconds)',m);self.assertIn('top-cents/100+0.5',m)
        self.assertIn('await finishVocalAudio594(wav,seconds,file.path)',read('Flutter/lib/daw_runtime.dart'));self.assertNotIn('Isolate.run(()=>vocalPeaks587(padded))',read('Flutter/lib/daw_runtime.dart'))
if __name__=='__main__':unittest.main(verbosity=2)
