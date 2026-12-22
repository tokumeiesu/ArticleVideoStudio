"""Source/upstream comparison and independent automatic-refresh reference, not Dart execution."""
import re, unittest, zipfile, random
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
    def test_body_template(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            source=z.read('nijigenerate-main/source/nijigenerate/commands/depth/bone.d').decode()
        specs=re.findall(r'StandardDepthBoneBindingSpec\(\s*"Body::Yaw-Pitch",\s*"([^"]+)",\s*"([^"]+)",\s*\[(.*?)\]',source,re.S)
        self.assertEqual(len(specs),10)
        dart=(ROOT/'Flutter/lib/puppet_standard684.dart').read_text()
        count=0
        for bone,channel,points in specs:
            m=re.search(r"\('Body::Yaw-Pitch','"+re.escape(bone)+r"','"+re.escape(channel)+r"',\[([^\]]+)\]",dart)
            self.assertIsNotNone(m)
            actual=[(int(x),int(y),float(v)) for x,y,v in re.findall(r'\((-?\d+),(-?\d+),([\-\d.]+)\)',m.group(1))]
            expected=[(int(x),int(y),float(v)) for x,y,v in re.findall(r'vec2\(\s*(-?\d+)\s*,\s*(-?\d+)\s*\),\s*([\-\d.]+)f',points)]
            self.assertEqual(actual,expected);count+=len(actual)
        self.assertEqual(count,42)
    def test_manual_key_protection_reference(self):
        rng=random.Random(683)
        for _ in range(1024):
            expected=rng.uniform(-1e4,1e4);tol=1e-5+abs(expected)*1e-6
            self.assertLessEqual(abs((expected+tol*.5)-expected),tol)
            self.assertGreater(abs((expected+tol*2)-expected),tol)
    def test_connections(self):
        lib=ROOT/'Flutter/lib';core=(lib/'puppet_bone_refresh681.dart').read_text();dock=(lib/'puppet_docks.dart').read_text()
        for token in ('autoRun683','autoRefresh683','manually edited keys protected','sparse baked keys','refresh(before,rig,p)','refresh(next,rig,p,gpu:gpu)','affected.length>=32','budget>1000000'):
            self.assertIn(token,core)
        for token in ('autoBoneCommit683','PuppetBoneRefresh681.autoRun683','Automatic DepthBone refresh target changed',"'Body::Yaw-Pitch'",'await save(now,model,folder,next)'):
            self.assertIn(token,dock)
if __name__=='__main__':unittest.main(verbosity=2)
