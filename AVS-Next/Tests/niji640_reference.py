"""Independent capture-clock/cache policy tests; does not execute Dart."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def dt(prev,now):
    return 0.0 if prev is None or now<prev or now-prev>250000 else min(.05,(now-prev)/1e6)
def reuse(dirty,signals,active,last):return not dirty and not signals and not active and last
class Test(unittest.TestCase):
    def test_clock_edges(self):
        self.assertEqual(dt(None,100),0);self.assertEqual(dt(0,33000),.033);self.assertEqual(dt(0,50000),.05)
        self.assertEqual(dt(0,250000),.05);self.assertEqual(dt(0,250001),0);self.assertEqual(dt(100,99),0)
    def test_random_clock(self):
        rng=random.Random(640)
        for _ in range(2000):
            prev=rng.randrange(10000000);elapsed=rng.randrange(-100000,500000);d=dt(prev,prev+elapsed)
            self.assertTrue(0<=d<=.05)
            if elapsed<0 or elapsed>250000:self.assertEqual(d,0)
            elif elapsed<=50000:self.assertAlmostEqual(d*1e6,elapsed)
            else:self.assertEqual(d,.05)
    def test_cache_truth_table(self):
        for flags in range(16):
            dirty,signals,active,last=[bool(flags&(1<<i)) for i in range(4)]
            self.assertEqual(reuse(dirty,signals,active,last),flags==8)
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';live=(lib/'niji_live607.dart').read_text();physics=(lib/'niji_live_physics640.dart').read_text();capture=(lib/'live_capture.dart').read_text();main=(lib/'main.dart').read_text();ratio=(lib/'niji_session607.dart').read_text()
        for token in ['physics=NijiLivePhysics640(doc)','puppetPlainPhysics637(p)','physics.validate()','physics.evaluate(session.defaults(),0)','!physics.continuous','physics.evaluate(values,now)','physics.drivenParameters.contains(i)','session.reset();physics.reset();','paintPuppetLive607','rawStraightRgba']:
            self.assertIn(token,live)
        for token in ['PuppetPhysicsSession639(doc)','session.issues.isNotEmpty','session.runtimeIssues.isNotEmpty','session.step(input,delta(previous,nowUs))','session.reset()','250000','.05']:
            self.assertIn(token,physics)
        self.assertIn('void reset()=>_smooth.clear()',ratio)
        self.assertIn('capture.startGenerated607(id,source.frame',main);self.assertIn('add_puppet_live_source607',main)
        self.assertIn('Duration(milliseconds:33)',capture);self.assertIn('_publish(s,frame)',capture)
        self.assertNotIn('editRoot(',physics);self.assertNotIn('.changed(',physics)
if __name__=='__main__':unittest.main(verbosity=2)
