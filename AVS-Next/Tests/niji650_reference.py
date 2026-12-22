"""Independent fixed-tick checkpoint policy reference, not Dart execution."""
import math, random, unittest
from collections import OrderedDict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def step(t,s):
    x,v,y,w=s
    a=math.sin(t/30)
    v=.97*v+(a-x)*.02; x+=v
    w=.92*w+(x-y)*.05; y+=w
    return x,v,y,w
class Replay:
    def __init__(self,cap=128):self.cache=OrderedDict();self.cap=cap;self.tick=-1;self.s=(0.,)*4;self.work=0
    def seek(self,target,limit=None):
        self.work=0
        best=max((i for i in self.cache if i<=target),default=-1)
        if self.tick>target or self.tick<best:
            self.tick=best
            if best<0:self.s=(0.,)*4
            else:self.s=self.cache[best];self.cache.move_to_end(best)
        while self.tick<target:
            if limit is not None and self.work>=limit:return None
            self.tick+=1;self.s=step(self.tick,self.s);self.work+=1
            if self.tick%60==0:
                self.cache[self.tick]=self.s;self.cache.move_to_end(self.tick)
                while len(self.cache)>self.cap:del self.cache[next(i for i in self.cache if i!=0)]
        return self.s
class Tests(unittest.TestCase):
    def test_random_seeks(self):
        s=(0.,)*4;truth=[]
        for i in range(18001):s=step(i,s);truth.append(s)
        rng=random.Random(650);r=Replay()
        for i in [18000,600,1200,18000]+[rng.randrange(18001) for _ in range(1000)]:
            self.assertEqual(r.seek(i),truth[i]);self.assertLessEqual(len(r.cache),128)
        self.assertIn(0,r.cache)
    def test_near_seek_reduces_work(self):
        r=Replay();r.seek(675);self.assertEqual(r.work,676)
        r.seek(372);self.assertEqual(r.work,12)
        r.seek(675);self.assertEqual(r.work,15)
        r.seek(675);self.assertEqual(r.work,0)
    def test_cancel_resume_and_eviction(self):
        r=Replay(cap=4);self.assertIsNone(r.seek(1000,limit=63));self.assertEqual(r.tick,62)
        self.assertEqual(r.seek(1000),Replay().seek(1000));self.assertLessEqual(len(r.cache),4)
        self.assertEqual(r.seek(65),Replay().seek(65));self.assertIn(0,r.cache)
    def test_actual_wiring(self):
        lib=ROOT/'Flutter/lib';t=(lib/'puppet_timeline642.dart').read_text();p=(lib/'puppet_physics639.dart').read_text();v=(lib/'puppet_timeline_view642.dart').read_text();f=(lib/'puppet_frame647.dart').read_text();e=(lib/'puppet_export649.dart').read_text()
        for token in ['checkpointInterval650=60,maxCheckpoints650=128','tick<=target&&tick>best','physics.restore650(cp)','physics.currentPose690(inputs(best/hz))','_checkpoints650.clear()','await Future<void>.delayed(Duration.zero)','cancelled?.call()==true','inputs(next/hz)']:self.assertIn(token,t)
        for token in ['d.initialized,d.motion.ax,d.motion.ay,d.motion.bx,d.motion.by,d.motion.omega,d.motion.vx,d.motion.vy','Map.unmodifiable','identical(checkpoint._owner,this)','outputs=Map.of(checkpoint._outputs)','{...base,...outputs}']:self.assertIn(token,p)
        self.assertNotIn('maxSteps=300',t);self.assertNotIn('先頭10秒',t)
        self.assertIn('evaluateAsync650(seconds!,cancelled:stale)',v);self.assertIn('if(!stale()){pose=result;}',v);self.assertIn('if(before==after)return',v)
        self.assertIn('evaluateAsync650(time,cancelled:cancelled650)',f);self.assertIn('cancelled650:()=>finished||cancel.existsSync()',e)
if __name__=='__main__':unittest.main(verbosity=2)
