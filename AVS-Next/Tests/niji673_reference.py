"""Independent numerical and source wiring tests, not a Dart/GPU run."""
import math, random, unittest, zipfile, tarfile, io
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
FILES=Path('/mnt/data')
def nearest(a,b):
    out=[]
    for p in a:
        ds=[(math.dist(p,q),i) for i,q in enumerate(b) if math.dist(p,q)<4]
        out.append(min(ds)[1] if ds else -1)
    if not any(i>=0 for i in out):raise ValueError('absent')
    return out
def world(m,p):return (m[0]*p[0]+m[2]*p[1]+m[4],m[1]*p[0]+m[3]*p[1]+m[5])
def local(m,p):
    x,y=p[0]-m[4],p[1]-m[5];d=m[0]*m[3]-m[1]*m[2]
    return ((m[3]*x-m[2]*y)/d,(-m[1]*x+m[0]*y)/d)
class Test(unittest.TestCase):
    def test_nearest_and_limits(self):
        self.assertEqual(nearest([(0,0),(10,0),(30,0)],[(10,0),(0,0)]),[1,0,-1]);self.assertEqual(nearest([(0,0)],[(1,0),(-1,0)]),[0])
        self.assertEqual(nearest([(0,0),(.1,0)],[(0,0)]),[0,0])
        for a,b in [([(0,0)],[(4,0)])]:
            with self.assertRaises(ValueError):nearest(a,b)
    def test_affine_blend_reciprocal(self):
        rng=random.Random(673)
        for _ in range(2000):
            def matrix():
                t=rng.uniform(-math.pi,math.pi);a,b=rng.uniform(.2,4),rng.uniform(.2,4);return [a*math.cos(t),a*math.sin(t),-b*math.sin(t),b*math.cos(t),rng.uniform(-40,40),rng.uniform(-40,40)]
            ma,mb=matrix(),matrix();a,b=world(ma,(2,3)),world(mb,(-1,4));w=rng.random();p=tuple(x*w+y*(1-w) for x,y in zip(a,b));q=tuple(y*(1-w)+x*w for x,y in zip(a,b))
            self.assertLess(math.dist(p,q),1e-10);self.assertLess(math.dist(world(ma,local(ma,p)),world(mb,local(mb,p))),1e-10)
    def test_source_wiring(self):
        for file,tokens in {'puppet_welding673.dart':['weldedLinks','targetUUID','scopeDocument','_denseFirst','weight','bins.putIfAbsent','1-weight'], 'puppet_pose606.dart':['PuppetWelding673.apply','evaluate(clean,values,pathPhysics690:pathPhysics690)','PuppetPose606(welded,0'], 'puppet_docks.dart':['weldingInspector673','(Drag a Part Here)','PuppetWelding673.change','PuppetSkinBatch630.writeGpu673','onChangeEnd:active'], 'puppet_skin_batch630.dart':['Isolate.run','gpu672:gpu673'], 'niji_live_rig641.dart':['PuppetWelding673.scopeDocument','PuppetPathNested671.scope']}.items():
            s=(ROOT/'Flutter/lib'/file).read_text()
            for t in tokens:self.assertIn(t,s)
    def test_upstream(self):
        with zipfile.ZipFile(FILES/'nijigenerate-main.zip') as z:
            s=z.read('nijigenerate-main/source/nijigenerate/core/math/welding.d').decode();self.assertIn('distanceLimit = 4',s);self.assertIn('indices[candidate.source]',s)
        with zipfile.ZipFile(FILES/'nijiexpose-main.zip') as z:
            data=z.read('nijiexpose-main/vendor/nicxlive.tar.gz')
        with tarfile.open(fileobj=io.BytesIO(data)) as tar:
            s=tar.extractfile(next(n for n in tar.getnames() if n.endswith('/core/nodes/drawable.cpp'))).read().decode()
            for t in ['"weldedLinks"','"targetUUID"','"indices"','1.0f - weight','weightedSelf *= weldingWeight']:self.assertIn(t,s)
if __name__=='__main__':unittest.main(verbosity=2)
