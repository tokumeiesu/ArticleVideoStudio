"""Verify authored upstream keys, oracle fixture integrity and source wiring; not Dart execution."""
import json, math, re, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
    def test_authored_template(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            upstream=z.read('nijigenerate-main/source/nijigenerate/commands/depth/bone.d').decode()
        dart=(ROOT/'Flutter/lib/puppet_standard684.dart').read_text()
        specs=re.findall(r'StandardDepthBoneBindingSpec\(\s*"([^"]+)",\s*"([^"]+)",\s*"([^"]+)",\s*\[(.*?)\]',upstream,re.S)
        self.assertEqual(len(specs),19)
        count=0
        for p,b,c,points in specs:
            expected=[(int(x),int(y),float(v)) for x,y,v in re.findall(r'vec2\(\s*(-?\d+)\s*,\s*(-?\d+)\s*\),\s*([-\d.]+)f',points)]
            match=re.search(r"\('"+re.escape(p)+r"','"+re.escape(b)+r"','"+re.escape(c)+r"',\[([^\]]+)\]",dart)
            self.assertIsNotNone(match)
            actual=[(int(x),int(y),float(v)) for x,y,v in re.findall(r'\((-?\d+),(-?\d+),([-\d.]+)\)',match.group(1))]
            self.assertEqual(actual,expected);count+=len(actual)
        self.assertEqual(count,80)
        self.assertIn('axis5 = [0.0f, 0.25f, 0.5f, 0.75f, 1.0f]',upstream)
    def test_oracle_fixture(self):
        cases=json.loads((ROOT/'Flutter/test/niji684_oracle.json').read_text())
        self.assertEqual(len(cases),128);count=0
        for c in cases:
            self.assertEqual(len(c['authored']),len(c['x']))
            for x,row in enumerate(c['authored']):
                self.assertEqual(len(row),len(c['y']))
                for y,v in enumerate(row):
                    got=c['expected'][x][y];self.assertTrue(math.isfinite(got));count+=1
                    if v is not None:self.assertEqual(v,got)
        self.assertEqual(count,2020)
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';core=(lib/'puppet_bone_refresh681.dart').read_text();solver=(lib/'puppet_sparse684.dart').read_text()
        for token in ("perBone[channel]={...b,'values':PuppetSparse684.resolve",'puppetStandard684.where',"'isSet':[for(final row in authored)","p['axis_points']=[[0.0,0.25,0.5,0.75,1.0]",'refresh(next,rig,p,gpu:gpu)'):
            self.assertIn(token,core)
        for token in ('interpolate(false);interpolate(true);','if(commits.isEmpty)corners();','extend(false);extend(true);','if(valid[x][y])return;','No authored sparse keys'):
            self.assertIn(token,solver)
if __name__=='__main__':unittest.main(verbosity=2)
