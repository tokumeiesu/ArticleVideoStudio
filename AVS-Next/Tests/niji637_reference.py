"""Independent reference checks: legacy physics equations and source integration.
Does not execute Dart. Uses a deterministic RK4 reference, not app UI.
"""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def rk(s,h,f):
    a=f(s);b=f([x+h*y/2 for x,y in zip(s,a)]);c=f([x+h*y/2 for x,y in zip(s,b)]);d=f([x+h*y for x,y in zip(s,c)])
    return [x+h*(v+2*w+2*y+z)/6 for x,v,w,y,z in zip(s,a,b,c,d)]
def map_output(mode,x,y,length,sx=1,sy=1):
    r=math.hypot(x,y)/length;a=math.atan2(-x,y)/math.pi
    u,v={'angle_length':(a,r),'length_angle':(r,a),'xy':(x/length,1-y/length),'yx':(1-y/length,x/length)}[mode]
    return u*sx,v*sy
def spring(s,g,L,w,da,dl,anchor=(0,0)):
    x,y,vx,vy=s;dx=x-anchor[0];dy=y-anchor[1];d=math.hypot(dx,dy);nx,ny=(dx/d,dy/d) if d>1e-9 else (0,1)
    rest=L-g/w**2;rad=vx*nx+vy*ny;tan=vx*ny-vy*nx
    r=-(d-rest)*w*w-rad*dl*2*w;t=-tan*da*2*math.sqrt(g/L)
    return vx,vy,r*nx+t*ny,g+r*ny-t*nx
class Test(unittest.TestCase):
    def test_pendulum_energy(self):
        g,L=9800,100;ratio=g/L
        def f(s):return s[1],-ratio*math.sin(s[0])-s[1]*.5*2*math.sqrt(ratio)
        def energy(s):return .5*s[1]**2+ratio*(1-math.cos(s[0]))
        s=[.6,0];old=energy(s)
        for _ in range(1500):
            s=rk(s,1/240,f);e=energy(s);self.assertLessEqual(e,old+1e-10);old=e
        self.assertLess(old,1e-8)
    def test_spring_equilibrium_and_damping(self):
        rng=random.Random(637)
        for _ in range(200):
            L=rng.uniform(10,500);g=rng.uniform(0,20000);w=2*math.pi*rng.uniform(.2,30)
            self.assertAlmostEqual(spring((0,L,0,0),g,L,w,.5,.5)[3],0,places=7)
            # Damping power is non-positive regardless of bone direction.
            theta=rng.uniform(-math.pi,math.pi);x,y=L*math.sin(theta),L*math.cos(theta);vx,vy=rng.uniform(-100,100),rng.uniform(-100,100)
            a=spring((x,y,vx,vy),g,L,w,.5,.5);b=spring((x,y,vx,vy),g,L,w,0,0)
            self.assertLessEqual((a[2]-b[2])*vx+(a[3]-b[3])*vy,1e-8)
        s=[0,100,0,0]
        for _ in range(2400):s=rk(s,1/240,lambda a:spring(a,9800,100,2*math.pi,.5,.5,(35,0)))
        self.assertAlmostEqual(s[0],35,places=3);self.assertAlmostEqual(s[1],100,places=3)
    def test_mapping(self):
        rng=random.Random(637)
        self.assertEqual(map_output('xy',0,100,100),(0,0));self.assertEqual(map_output('angle_length',0,100,100),(0,1))
        for _ in range(1000):
            angle=rng.uniform(-math.pi+.001,math.pi-.001);r=rng.uniform(.05,3);x=-math.sin(angle)*r*100;y=math.cos(angle)*r*100
            a,b=map_output('angle_length',x,y,100);self.assertAlmostEqual(a,angle/math.pi);self.assertAlmostEqual(b,r)
            u,v=map_output('xy',x,y,100);self.assertAlmostEqual(u,-r*math.sin(angle));self.assertAlmostEqual(v,1-r*math.cos(angle))
            self.assertEqual(map_output('yx',x,y,100),(v,u));self.assertEqual(map_output('length_angle',x,y,100),(b,a))
    def test_auto_rotation_keys(self):
        # Signed axis [-1,1] and full linear keys [-pi,0,pi] -> mapped angle.
        for i in range(-1000,1001):
            theta=math.pi*i/1000;x=math.sin(-theta);y=math.cos(theta);t=map_output('angle_length',x,y,1)[0];u=(t+1)/2
            value=(-math.pi+2*u*math.pi) if u<=.5 else (2*u-1)*math.pi
            self.assertAlmostEqual(value,theta)
    def test_wiring(self):
        p=(ROOT/'Flutter/lib/puppet_physics637.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text();doc=(ROOT/'Flutter/lib/puppet_document.dart').read_text();t=(ROOT/'Flutter/lib/puppet_topology610.dart').read_text()
        for s in ('spring_pendulum','angle_length','param','output_scale','PuppetPhysics637','autoRotate','transform.r.z','doc.canWrapGrid613','PuppetAxis606','rk([bx,by,vx,vy]'):self.assertIn(s,p)
        for s in ('physicsInspector637()','PuppetPhysics637.autoRotate','PuppetPhysics637.create','PuppetPhysics637.change','PuppetPhysics637.driven','PuppetPose606.evaluate(widget.doc','timer?.cancel()','motion.step(dt,x,y)','Auto-Physics / 単一Part回転'):self.assertIn(s,d)
        self.assertIn('puppetPlainPhysics637',doc);self.assertIn('puppetPlainPhysics637',t)
if __name__=='__main__':unittest.main(verbosity=2)
