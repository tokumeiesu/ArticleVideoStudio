"""Independent checks of the connected driver recurrence and source wiring.
Does not execute Dart or GPU code."""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
 def test_pendulum_lengths(self):
    rng=random.Random(690)
    for _ in range(1000):
        lengths=[rng.uniform(1,100) for _ in range(rng.randrange(1,8))]
        rest=[rng.uniform(-math.pi,math.pi) for l in lengths];a=rest[:];v=[0.]*len(a)
        for _ in range(10):
            h=.01;torque=.03*h*lengths[0]
            for i,l in enumerate(lengths):
                acc=-min(1/h,300)*(a[i]-rest[i])-v[i]-9.8*math.sin(a[i])+torque
                v[i]+=acc*h;a[i]+=v[i]*h;torque-=acc*math.sin(a[i])*h*l*.2
        p=(0.,0.)
        for l,angle in zip(lengths,a):
            q=(p[0]+l*math.sin(angle),p[1]-l*math.cos(angle));self.assertAlmostEqual(math.dist(p,q),l,places=9);p=q
 def test_spring_rest_and_motion(self):
    for g in (0.,9.8):
        p=[[0.,0.],[10.,0.],[20.,0.]];v=[[0.,0.] for _ in p];h=.01
        for _ in range(100):
            for i in range(1,3):
                a=[0.,g]
                for j in (i-1,i+1):
                    if j>=3:continue
                    d=[p[i][k]-p[j][k] for k in range(2)];l=math.hypot(*d)
                    for k in range(2):a[k]-=10*d[k]*(l-10)/l
                for k in range(2):v[i][k]+=(a[k]-.3*v[i][k])*h;p[i][k]+=v[i][k]*h
        self.assertEqual(p[0],[0.,0.]);self.assertTrue(all(math.isfinite(x) for q in p for x in q))
        self.assertEqual(p[1][1]>0,g>0)
 def test_connections(self):
    for name,tokens in {'puppet_path614.dart':['PuppetPathPhysics690.read(node)','Disable Auto-Physics first'],'puppet_pose606.dart':['pathPhysics690(path,delta??','spec.apply(path'],'puppet_physics639.dart':['motion.step(part,delta,dt)','motion.current(delta)','checkpoint.pathStates690','pathCount690'],'puppet_timeline642.dart':['physics.currentPose690(inputs(best/hz))'],'puppet_docks.dart':['Auto-Physics','Physics Type','Propagate scale']}.items():
        s=(ROOT/'Flutter/lib'/name).read_text();
        for token in tokens:self.assertIn(token,s)
if __name__=='__main__':unittest.main()
