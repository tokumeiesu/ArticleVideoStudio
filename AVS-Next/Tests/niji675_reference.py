"""Independent reference for disjoint multi-link welding and straight seam splits."""
import math, random, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def apply(parts,links):
    result=[p.copy() for p in parts];used=set()
    for a,b,edges,w in links:
        for i,j in edges:
            if (a,i) in used or (b,j) in used:raise ValueError('overlap')
            used.update(((a,i),(b,j)))
            v=tuple(x*w+y*(1-w) for x,y in zip(parts[a][i],parts[b][j]))
            result[a][i]=result[b][j]=v
    return result
def area(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
class Test(unittest.TestCase):
    def test_disjoint_order(self):
        rng=random.Random(675)
        for _ in range(2000):
            p=[[(rng.uniform(-100,100),rng.uniform(-100,100)) for _ in range(4)] for _ in range(3)]
            links=[(0,1,[(0,2),(1,3)],rng.random()),(0,2,[(2,0),(3,1)],rng.random())]
            r=apply(p,links);self.assertEqual(r,apply(p,links[::-1]));self.assertEqual(r[0][0],r[1][2]);self.assertEqual(r[0][3],r[2][1]);self.assertEqual(r[1][0],p[1][0])
    def test_overlap(self):
        p=[[(0,0)] for _ in range(3)]
        with self.assertRaises(ValueError):apply(p,[(0,1,[(0,0)],.5),(0,2,[(0,0)],.5)])
    def test_boundary_split(self):
        rng=random.Random(1675)
        for _ in range(2000):
            a,b,c=[(rng.uniform(-50,50),rng.uniform(-50,50)) for _ in range(3)];u=rng.uniform(.001,.999)
            n=tuple(x+(y-x)*u for x,y in zip(a,b));old=area(a,b,c);f,g=area(a,n,c),area(n,b,c)
            self.assertAlmostEqual(f+g,old,places=8);self.assertAlmostEqual(f,old*u,places=8);self.assertGreater(f*old,0);self.assertGreater(g*old,0)
    def test_wiring(self):
        for file,tokens in {'puppet_welding673.dart':['PuppetWeldRefine675.refine','Welding接合頂点重複未対応','targetIndex','changed.putIfAbsent','...links(p)'], 'puppet_weld_refine675.dart':['allowed687','uv.add','idx.setRange','idx.addAll([n,b,c])','dist<best','coarseEdges=boundary(idx)'], 'puppet_docks.dart':['targetIndex:PuppetWelding673.target(doc,link).index','(Drag a Part Here)']}.items():
            s=(ROOT/'Flutter/lib'/file).read_text()
            for token in tokens:self.assertIn(token,s)
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            s=z.read('nijigenerate-main/source/nijigenerate/core/math/welding.d').decode()
            for t in ['ngRefineWeldingMesh','boundaryEdges','result.indices ~= [vertex, b, c]','ngMatchWeldingVertices']:self.assertIn(t,s)
if __name__=='__main__':unittest.main(verbosity=2)
