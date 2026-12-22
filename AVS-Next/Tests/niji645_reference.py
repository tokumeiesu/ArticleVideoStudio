"""Independent arithmetic and integration checks, not Dart execution."""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def frame_at(start,t,dt,n,loop):
    f=start+math.floor(t/dt)
    return f%n if loop else min(f,n-1)
def y_at(v,h,lo,hi):return 18+(1-min(1,max(0,(v-lo)/(hi-lo))))*max(1,h-36)
def value_at(y,h,lo,hi):return lo+(hi-lo)*min(1,max(0,1-(y-18)/max(1,h-36)))
class Tests(unittest.TestCase):
    def test_roundtrip_and_clamp(self):
        rng=random.Random(645)
        for _ in range(2000):
            lo=rng.uniform(-100,0);hi=lo+rng.uniform(.01,200);v=rng.uniform(lo,hi);h=rng.uniform(40,1000)
            self.assertAlmostEqual(value_at(y_at(v,h,lo,hi),h,lo,hi),v,places=9)
            self.assertAlmostEqual(value_at(-100,h,lo,hi),hi);self.assertAlmostEqual(value_at(h+100,h,lo,hi),lo)
    def test_clock_loop_and_stop(self):
        for n in [1,2,11,1001]:
            for start in [0,n-1]:
                for dt in [.125,.25,.5]:
                    for steps in [0,1,n,n*3+7]:
                        self.assertEqual(frame_at(start,steps*dt,dt,n,True),(start+steps)%n)
                        self.assertEqual(frame_at(start,steps*dt,dt,n,False),min(start+steps,n-1))
    def test_timer_jitter(self):
        rng=random.Random(646);elapsed=0
        for _ in range(1000):
            elapsed+=rng.uniform(.001,.12)
            self.assertEqual(frame_at(3,elapsed,.125,51,True),(3+int(elapsed*8))%51)
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';view=(lib/'puppet_anim_view643.dart').read_text();curve=(lib/'puppet_anim_curve645.dart').read_text();sampler=(lib/'puppet_timeline642.dart').read_text()
        for token in ['PuppetAnimCurve645','a.laneValue645','onCommit:','replace:true','Timer.periodic','Stopwatch()','stop645();value.dispose()','loop:loop645','Navigator.pop(context,draft)']:self.assertIn(token,view)
        for token in ['onVerticalDragStart','onVerticalDragUpdate','onVerticalDragCancel','onVerticalDragEnd','w.sample(f)','range.normalized(value)','f-1e-6']:self.assertIn(token,curve)
        self.assertIn('return lanes.firstWhere((l)=>l.index==parameter&&l.axis==axis).sample(',sampler)
if __name__=='__main__':unittest.main(verbosity=2)
