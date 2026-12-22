"""Independent numerical and source-wiring checks, not Dart execution."""
import math, random, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def rotation(p,z,yaw,pitch):
    x,y=p;cy,sy=math.cos(yaw),math.sin(yaw);cp,sp=math.cos(pitch),math.sin(pitch)
    return x*cy+z*sy,y*cp-(-x*sy+z*cy)*sp

def matrix_reference(p,z,yaw,pitch):
    v=(*p,z)
    ry=((math.cos(yaw),0,math.sin(yaw)),(0,1,0),(-math.sin(yaw),0,math.cos(yaw)))
    rx=((1,0,0),(0,math.cos(pitch),-math.sin(pitch)),(0,math.sin(pitch),math.cos(pitch)))
    m=lambda a,b:tuple(sum(x*y for x,y in zip(row,b)) for row in a)
    return m(rx,m(ry,v))[:2]
class Tests(unittest.TestCase):
    def test_identity_and_sign(self):
        self.assertEqual(rotation((2,5),-10,0,0),(2,5))
        x,y=rotation((0,0),-10,math.pi/2,0);self.assertAlmostEqual(x,-10);self.assertAlmostEqual(y,0)
        x,y=rotation((0,0),-10,0,math.pi/2);self.assertAlmostEqual(x,0);self.assertAlmostEqual(y,10)
    def test_matrix_projection(self):
        rng=random.Random(622)
        for _ in range(1000):
            p=(rng.uniform(-1000,1000),rng.uniform(-1000,1000));z=rng.uniform(-1000,1000);a,b=(rng.uniform(-1,1) for _ in range(2))
            for x,y in zip(rotation(p,z,a,b),matrix_reference(p,z,a,b)):self.assertAlmostEqual(x,y,places=10)
    def test_local_pivot(self):
        pivot=(10,30);point=(15,60);q=tuple(x-y for x,y in zip(point,pivot));r=rotation(q,-5,.4,.3)
        shifted=tuple(x+y for x,y in zip(r,pivot));delta=tuple(x-y for x,y in zip(shifted,point))
        for x,y in zip(delta,(r[0]-q[0],r[1]-q[1])):self.assertAlmostEqual(x,y)
    def test_source_and_guards(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            s=z.read('nijigenerate-main/source/nijigenerate/commands/depth/bone.d').decode()
        for t in ['ngDepthBoneKeyProjection','skinMatrix','depthBoneSourceRestLocal','depthWorldScale']:self.assertIn(t,s)
        s=(ROOT/'Flutter/lib/puppet_depth_bake622.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for t in ['PuppetDepth619.editable','PuppetGridDeformer612.directScope617','DepthRigRoot','key.validateGrid','&&!replace','return key.write','-depths[i]*unit','q.dx-p.dx']:self.assertIn(t,s)
        for t in ['Depth → Deform Key','PuppetDepthBake622.write','PuppetPose606.evaluate(next','PuppetTextureCanvas(doc:previewDoc','now.snapshot[\'revision\']!=revision','save(now,model,folder,result)']:self.assertIn(t,d)
if __name__=='__main__':unittest.main(verbosity=2)
