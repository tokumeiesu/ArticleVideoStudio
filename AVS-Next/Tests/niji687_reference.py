"""Independent numerical and wiring tests, not executed Dart code."""
import math, random, unittest, zipfile, tarfile, io
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def gather_scatter(a,b,pairs,w):
    aa=[list(v) for v in a];bb=[list(v) for v in b]
    for i,j in pairs:
        for k in range(2):
            goal=a[i][k]*w+b[j][k]*(1-w)
            aa[i][k]=goal;bb[j][k]+=goal-b[j][k]
    return aa,bb

class Test(unittest.TestCase):
    def test_dense_scatter(self):
        rng=random.Random(687)
        for _ in range(2000):
            n=rng.randrange(2,16);a=[[rng.uniform(-100,100) for _ in range(2)] for _ in range(n)];b=[[rng.uniform(-100,100) for _ in range(2)]];w=rng.random()
            aa,bb=gather_scatter(a,b,[(i,0) for i in range(n)],w)
            for k in range(2):
                self.assertAlmostEqual(bb[0][k],b[0][k]+w*sum(v[k]-b[0][k] for v in a),places=9)
                for i in range(n):self.assertAlmostEqual(aa[i][k],a[i][k]*w+b[0][k]*(1-w))
    def test_key_interpolation_commutes(self):
        rng=random.Random(1687)
        for _ in range(2000):
            u=rng.random();f=rng.random()
            a,b,da,db,ea,eb=[rng.uniform(-100,100) for _ in range(6)]
            mix=lambda x,y,t:x+(y-x)*t
            rest=mix(a,b,u);key=mix(mix(da,db,u),mix(ea,eb,u),f)
            self.assertAlmostEqual(rest+key,mix(a+mix(da,ea,f),b+mix(db,eb,f),u),places=10)
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            s=z.read('nijigenerate-main/source/nijigenerate/core/math/welding.d').decode()
            self.assertIn('== [0, 0, 1]',s);self.assertIn('If a dense-side representative was removed',s)
        with zipfile.ZipFile('/mnt/data/nijiexpose-main.zip') as z:
            raw=z.read('nijiexpose-main/vendor/nicxlive.tar.gz')
        with tarfile.open(fileobj=io.BytesIO(raw)) as tar:
            s=tar.extractfile(next(n for n in tar.getnames() if n.endswith('/core/nodes/drawable.cpp'))).read().decode()
            self.assertIn('scatterAddVec2(localTarget, targetIndices, origDeformation, changed)',s)
    def test_wiring(self):
        w=(ROOT/'Flutter/lib/puppet_welding673.dart').read_text();r=(ROOT/'Flutter/lib/puppet_weld_refine675.dart').read_text();pose=(ROOT/'Flutter/lib/puppet_pose606.dart').read_text()
        for t in ['_denseFirst(fwd,rev)','bx[index]+=goal[k]-baseB[index]','PuppetWeldRefine675.refine','Welding接合頂点重複未対応']:self.assertIn(t,w)
        for t in ['key.validateGrid','splits.add((a,b,tBest))','v.add(v[a*2+k]+(v[b*2+k]-v[a*2+k])*t)','PuppetDocument.parse(next.encode())']:self.assertIn(t,r)
        self.assertIn('PuppetWelding673.apply',pose)
if __name__=='__main__':unittest.main(verbosity=2)
