"""Independent mixed-filter algebra and source wiring, not Dart execution."""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
 def test_pre_post_noncommuting(self):
    r=random.Random(708)
    for i in range(2400):
        p=(r.uniform(-40,40),r.uniform(-40,40));shift=(r.uniform(-10,10),r.uniform(-10,10));angle=r.uniform(-math.pi,math.pi)
        c,s=math.cos(angle),math.sin(angle)
        def translate(q):return (q[0]+shift[0],q[1]+shift[1])
        def rotate(q):return (c*q[0]-s*q[1],s*q[0]+c*q[1])
        stages=[(False,translate),(True,rotate)]
        if i%2:stages.reverse()
        actual=p
        for _,f in sorted(stages,key=lambda stage:stage[0]):actual=f(actual)
        expected=(c*(p[0]+shift[0])-s*(p[1]+shift[1]),s*(p[0]+shift[0])+c*(p[1]+shift[1]))
        self.assertLess(math.dist(actual,expected),1e-10)
    self.assertNotEqual((3,4),(-4,3))
 def test_source_connections(self):
    for f,tokens in {
      'puppet_path_nested671.dart':['mixedScope708','mixedPose708',"p.raw['physics']==null",'for(final dynamicMode in [false,true])','descendant708:true','gpu668:i==filters.length-1?(data)=>curves[leaf.index]=data'],
      'puppet_pose606.dart':['PuppetPathNested671.mixedPose708','PuppetPathNested671.evaluate','nestedPaths671.contains(path.index)'],
      'puppet_path614.dart':['canSwitchDynamic708','PuppetPathNested671.mixedScope708(next,index)','bool descendant708=false'],
      'puppet_docks.dart':['Mixed Path / Pre → Post','PuppetPath614.canSwitchDynamic708'],
      'puppet_keys609.dart':['PuppetPathNested671.mixedScope708(doc,part)'],
      'niji_live_rig641.dart':['PuppetPathNested671.mixedScope708(doc,p.index)'],
      'puppet_path_bake692.dart':['Static driverless Path required'],
      'puppet_physics639.dart':['directDynamicScope689(doc,part.index)']}.items():
        for t in tokens:self.assertIn(t,(ROOT/'Flutter/lib'/f).read_text())
if __name__=='__main__':unittest.main(verbosity=2)
