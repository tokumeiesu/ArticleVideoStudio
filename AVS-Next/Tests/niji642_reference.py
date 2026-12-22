"""Independent timing/interpolation reference and wiring checks, not Dart execution."""
import math,random,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def source(start,duration,offset,tick,rate,parents=()):
    if not start<=tick<start+duration or any(not a<=tick<a+b for a,b in parents):return None
    return (tick-start+offset)/rate
def sample(mode,t,p,v,w,q,tension):
    if mode=='Nearest':return w if t>.5 else v
    if mode=='Stepped':return v
    if mode=='Linear':return v+(w-v)*t
    if mode=='Cubic':return (-.5*p+1.5*v-1.5*w+.5*q)*t**3+(p-2.5*v+2*w-.5*q)*t**2+(-.5*p+.5*w)*t+v
    m=2*tension;h=max(0,min(1,-2*t**3+3*t*t+m*(2*t**3-3*t*t+t)));return v+(w-v)*h
class Tests(unittest.TestCase):
    def test_clip(self):
        self.assertIsNone(source(500,1000,250,499,1000));self.assertEqual(source(500,1000,250,500,1000),.25)
        self.assertIsNone(source(500,1000,250,1500,1000));self.assertIsNone(source(500,1000,250,550,1000,[(600,1000)]))
        self.assertEqual(source(500,1000,250,750,1000,[(600,1000)]),.5)
    def test_interpolation(self):
        rng=random.Random(642)
        for _ in range(1000):
            p,v,w,q=[rng.uniform(-3,3) for _ in range(4)];t=rng.random();m=rng.random()
            self.assertAlmostEqual(sample('Cubic',t,p,v,w,q,m),.5*((2*v)+(-p+w)*t+(2*p-5*v+4*w-q)*t*t+(-p+3*v-3*w+q)*t**3))
            h=(2*t**3-3*t*t+1)*0+(-2*t**3+3*t*t)+((t**3-2*t*t+t)+(t**3-t*t))*2*m
            self.assertAlmostEqual(sample('Bezier',t,p,v,w,q,m),v+(w-v)*max(0,min(1,h)))
            self.assertAlmostEqual(sample('Linear',t,p,v,w,q,m),v*(1-t)+w*t)
        self.assertEqual(sample('Nearest',.5,0,1,2,3,.5),1);self.assertEqual(sample('Stepped',1,0,1,2,3,.5),1)
    def test_replay(self):
        # History-dependent dummy solver; replay must use same integer steps.
        step=-1;state=0
        def seek(t):
            nonlocal step,state
            target=math.floor(t*30+1e-8)
            if target<step:step=-1;state=0
            while step<target:
                step+=1;state=state*.97+math.sin(step/30)
            return state
        direct=seek(3.2);seek(.15);self.assertEqual(seek(3.2),direct);self.assertEqual(seek(3.201),direct)
        seek(0);[seek(i/30) for i in range(97)];self.assertEqual(seek(3.2),direct)
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';src=(lib/'puppet_timeline642.dart').read_text();view=(lib/'puppet_timeline_view642.dart').read_text();dock=(lib/'puppet_docks.dart').read_text()
        for token in ['PuppetPhysicsSession639(doc)','_prepare650(target)','inputs(next/hz)','source_in','checkpointInterval650=60','merge mode未対応','final values=inputs(seconds),prior=_staticInputs664','PuppetPose606.evaluate(doc,values)','if(physics.activeCount==0)return _evaluateStatic664(seconds)','2D clip parent cycle']:self.assertIn(token,src)
        self.assertIn('PuppetTimelineView642(',dock);self.assertIn('tick:s.transport.tick,rate:s.transport.rate',dock);self.assertIn('PuppetTextureCanvas(doc:pose!.document',view)
        self.assertNotIn('editRoot(',src);self.assertNotIn('.changed(',src)
if __name__=='__main__':unittest.main(verbosity=2)
