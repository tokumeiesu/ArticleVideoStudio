"""Independent upstream constants and authored-rest fit reference, not Dart execution."""
import math, random, re, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
    def test_templates(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            source=z.read('nijigenerate-main/source/nijigenerate/commands/depth/bone.d').decode()
        dart=(ROOT/'Flutter/lib/puppet_standard684.dart').read_text()
        for name,expected in [('Body::Roll',6),('Face::Yaw-Pitch',2)]:
            data=re.findall(r'StandardDepthBoneBindingSpec\(\s*"'+re.escape(name)+r'",\s*"([^"]+)",\s*"([^"]+)",\s*\[(.*?)\]',source,re.S)
            self.assertEqual(len(data),expected)
            for bone,channel,points in data:
                m=re.search(r"\('"+re.escape(name)+r"','"+re.escape(bone)+r"','"+re.escape(channel)+r"',\[([^\]]+)\]",dart)
                self.assertIsNotNone(m)
                actual=[(int(x),int(y),float(v)) for x,y,v in re.findall(r'\((-?\d+),(-?\d+),([\-\d.]+)\)',m.group(1))]
                expected_points=[(int(x),int(y),float(v)) for x,y,v in re.findall(r'vec2\(\s*(-?\d+)\s*,\s*(-?\d+)\s*\),\s*([\-\d.]+)f',points)]
                self.assertEqual(actual,expected_points)
    def test_depth_fit_reference(self):
        r=random.Random(682)
        for _ in range(1024):
            points=[(r.uniform(-100,100),r.uniform(-100,100),r.uniform(-1,1)) for _ in range(12)]
            h=(r.uniform(-100,100),r.uniform(-100,100),r.uniform(-100,100));t=tuple(v+r.uniform(-20,20) for v in h)
            q=min(points,key=lambda p:(p[0]-h[0])**2+(p[1]-h[1])**2)
            unit=max(1,max(max(p[i] for p in points)-min(p[i] for p in points) for i in (0,1))*.42/2.9)
            z=(q[2]*r.uniform(.01,3)+r.uniform(-1,1))*unit
            head=(h[0],h[1],z);tail=(t[0],t[1],t[2]+z-h[2]);child=r.uniform(-100,100)
            self.assertAlmostEqual(math.dist(head,tail),math.dist(h,t),places=10)
            self.assertAlmostEqual(z+(child-z),child,places=10)
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';fit=(lib/'puppet_depth_fit682.dart').read_text();dock=(lib/'puppet_docks.dart').read_text()
        for t in ('Fit Z requires an unbaked depth rig','PuppetDepth619.read(target)==null','PuppetDepthTools621.displayScale(points)','PuppetBone626.sourceValue','fitted[parent]','trans[2]=z-parentZ','Isolate.run'):self.assertIn(t,fit)
        for t in ('Fit Z to Depth','PuppetDepthFit682.run','Depth fit target changed','PuppetBoneRefresh681.addStandard682','PopupMenuButton<String>'):self.assertIn(t,dock)
if __name__=='__main__':unittest.main(verbosity=2)
