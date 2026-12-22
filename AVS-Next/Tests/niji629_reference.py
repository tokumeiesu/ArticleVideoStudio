"""Independent analytic two-link geometry and source wiring; not Dart execution."""
import math,random,unittest
from pathlib import Path
from niji628_reference import rest,euler,qmul,inverse,apply,add,sub,mul
ROOT=Path(__file__).resolve().parents[1]
def norm(v):return math.hypot(*v)
def wrap(a):return math.atan2(math.sin(a),math.cos(a))
def solve(l1,l2,target,upper_angle,reverse):
    dist=norm(target);phi=math.atan2(target[1],target[0]) if dist>1e-10 else upper_angle
    r=max(abs(l1-l2),min(dist,l1+l2))
    alpha=math.pi/2 if r<1e-10 else math.acos(max(-1,min(1,(l1*l1+r*r-l2*l2)/(2*l1*r))))
    angle=phi+(-alpha if reverse else alpha)
    joint=(l1*math.cos(angle),l1*math.sin(angle));goal=(r*math.cos(phi),r*math.sin(phi))
    return joint,goal
class Tests(unittest.TestCase):
    def test_random_reachable_and_unreachable(self):
        rng=random.Random(629)
        for _ in range(1500):
            l1,l2=(rng.uniform(.1,1000) for _ in range(2));target=(rng.uniform(-2000,2000),rng.uniform(-2000,2000))
            for reverse in (False,True):
                j,g=solve(l1,l2,target,0,reverse)
                self.assertAlmostEqual(norm(j),l1,places=7)
                self.assertAlmostEqual(norm(sub(g,j)),l2,places=7)
                self.assertAlmostEqual(norm(g),max(abs(l1-l2),min(norm(target),l1+l2)),places=7)
    def test_folded_root(self):
        for reverse in (False,True):
            j,g=solve(100,100,(0,0),.3,reverse);self.assertAlmostEqual(norm(j),100);self.assertEqual(g,(0,0))
    def test_rotation_sign_for_antiparallel_rest(self):
        for direction in [(0,-1,0),(0,1,0),(1,0,0),(1,2,0)]:
            r=rest(direction,0);axis=apply(r,(0,0,1));v=apply(r,(0,1,0));angle=.7
            a=apply(qmul(r,euler(0,0,angle*math.copysign(1,axis[2]))),(0,1,0))
            self.assertAlmostEqual(a[0],v[0]*math.cos(angle)-v[1]*math.sin(angle));self.assertAlmostEqual(a[1],v[0]*math.sin(angle)+v[1]*math.cos(angle))
    def test_connections(self):
        c=(ROOT/'Flutter/lib/puppet_ik629.dart').read_text();ui=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for v in ['PuppetSkin628.runtime','axis.z.sign','lockRotation','lockToRoot','allowParentToTargets','hingeAxis','onPanUpdate','Map<int,SkinPose628>.of(poses)']:self.assertIn(v,c)
        for v in ['PuppetIk629.solve','PuppetIkCanvas629','poses..clear()..addAll(solved)','2-Bone IK (XY)','PuppetSkin628.write','ikError!=null']:self.assertIn(v,ui)
if __name__=='__main__':unittest.main(verbosity=2)
