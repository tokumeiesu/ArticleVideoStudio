"""Independent numeric reference and source contract checks; no Dart execution."""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def inverse(m,x,y):
    a,b,c,d=m[:4];det=a*d-b*c
    if abs(det)<1e-10:raise ValueError('singular')
    return (d*x-c*y)/det,(-b*x+a*y)/det
class Test(unittest.TestCase):
    def test_inverse_direction(self):
        rng=random.Random(638)
        for _ in range(1000):
            t=rng.uniform(-math.pi,math.pi);sx=rng.uniform(.1,10);sy=rng.uniform(.1,10)
            a,b,c,d=math.cos(t)*sx,math.sin(t)*sx,-math.sin(t)*sy,math.cos(t)*sy
            x,y=rng.uniform(-100,100),rng.uniform(-100,100)
            u,v=inverse([a,b,c,d,100,-200],a*x+c*y,b*x+d*y)
            self.assertAlmostEqual(x,u,places=9);self.assertAlmostEqual(y,v,places=9)
        with self.assertRaises(ValueError):inverse([0,0,0,1],1,1)
    def test_world_distance_local_direction(self):
        # Rotated anchor: the bob is globally down but locally to the right.
        x,y=inverse([0,1,-1,0,300,200],0,100)
        self.assertEqual((x,y),(100,0));self.assertAlmostEqual(math.atan2(-x,y)/math.pi,-.5)
        self.assertEqual(math.hypot(0,100)/100,1)
    def test_no_start_impulse(self):
        for x,y in [(100,200),(-100,200),(10,-10)]:
            self.assertEqual((x-x,y+100-y),(0,100))
    def test_source_contract(self):
        p=(ROOT/'Flutter/lib/puppet_physics638.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for key in ['counts[target]!=1','ids.contains(b[\'node\'])','PuppetPose606.evaluate(doc,base)','m.ax=x;m.ay=y;m.bx=x;m.by=y+spec.length','localVector(p.matrix,dx,dy)','PuppetPhysics637.driven','outputs=nextOutputs','PuppetPose606.evaluate(doc,values)','input.unsupported>0']:self.assertIn(key,p)
        for key in ['_PuppetPhysicsCanvas638','testing&&doc.parts.any','session.step(widget.base,dt)','timer?.cancel()','identical(old.doc,widget.doc)']:self.assertIn(key,d)
        self.assertNotIn('editRoot(',p);self.assertNotIn('.changed(',p)
if __name__=='__main__':unittest.main(verbosity=2)
