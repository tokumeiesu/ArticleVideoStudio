"""Source/number reference tests, not execution of Flutter."""
import unittest, math, random, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CODE=(ROOT/'Flutter/lib/puppet_bone626.dart').read_text()
UI=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
    UP=z.read('nijigenerate-main/source/nijigenerate/commands/depth/bone.d').decode()
    MODEL=z.read('nijigenerate-main/source/nijigenerate/ext/nodes/exdepthbone.d').decode()
class Tests(unittest.TestCase):
    def test_native_settings(self):
        for field in ['weight','depthOffset','depthScale','rotation','maxInfluences','radiusScale','minimumRadius','falloff']:
            self.assertIn('putKey("'+field+'")',MODEL)
            self.assertIn("'"+field+"'",CODE);self.assertIn("'"+field+"'",UI)
        self.assertIn('setting.weight < 0',UP);self.assertIn('setting.depthScale < 0.01f',UP)
        self.assertIn('math.max(0.0,value)',CODE);self.assertIn('math.max(.01,value)',CODE)
    def test_rotation_reference(self):
        rng=random.Random(626)
        for _ in range(1000):
            a=rng.uniform(-10000,10000);r=math.fmod(a+math.pi,2*math.pi)
            if r<0:r+=2*math.pi
            self.assertAlmostEqual(r-math.pi,(a+math.pi)%(2*math.pi)-math.pi)
        self.assertIn('((v+math.pi)%(2*math.pi))-math.pi',CODE)
    def test_rest_edit_preserves_pose(self):
        start=CODE.index('static PuppetDocument moveRest');end=CODE.index('static Json binding')
        move=CODE[start:end]
        self.assertIn('v[0]+=delta.dx;v[1]+=delta.dy',move);self.assertNotIn('v[2]',move);self.assertNotIn("['transform']",move)
        self.assertIn("r[tail?'restTail':'restHead']=v",move);self.assertIn('b.restHead = nextHead',UP)
    def test_connections_and_preservation(self):
        for t in ['PuppetBoneOverlay626','PuppetBone626.moveRest','PuppetBone626.editSource','PuppetBone626.editRule','boneActive625&&!meshPan609','boneCommit625']:
            self.assertIn(t,UI)
        for t in ['...rule(entry),field:v','byId[id]','onPanCancel:()=>setState(reset)','old.doc!=widget.doc','PuppetBone625.check(d)','Missing source bone']:
            self.assertIn(t,CODE)
if __name__=='__main__':unittest.main(verbosity=2)
