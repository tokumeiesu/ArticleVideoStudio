"""Independent residual/bake reference and production wiring; not Dart execution."""
import math,random,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
 def test_translation_bake_residual(self):
    r=random.Random(721);count=0
    for _ in range(1000):
      n=r.randint(2,7);drivers={i for i in range(n) if r.random()<.5} or {n-1}
      keys=[[(r.uniform(-5,5),r.uniform(-5,5)) for _ in range(2)] for _ in range(n)]
      residual={i:(r.uniform(-2,2),r.uniform(-2,2)) for i in drivers};t=r.random()
      for j in range(8):
        p=(r.uniform(-10,10),r.uniform(-10,10));d=[tuple((1-t)*a+t*b for a,b in zip(*k)) for k in keys]
        expected=tuple(p[k]+sum(v[k] for v in d)+sum(v[k] for v in residual.values()) for k in range(2))
        baked=tuple(p[k]+(1-t)*sum(a[0][k] for a in keys)+t*sum(a[1][k] for a in keys) for k in range(2))
        actual=tuple(baked[k]+sum(v[k] for v in residual.values()) for k in range(2))
        self.assertLess(math.dist(expected,actual),1e-10);count+=1
    print('translation residual reference:',count)
 def test_nonlinear_not_equivalent(self):
    # Combined curve and separate residual are not in general the same.
    a=(1,0);rot=lambda p:(-p[1],p[0]);combined=rot((a[0]+2,a[1]));baked=rot(a);residual=(baked[0]+2,baked[1]);self.assertNotEqual(combined,residual)
 def test_source_connections(self):
    lib=ROOT/'Flutter/lib';n=(lib/'puppet_path_nested671.dart').read_text();b=(lib/'puppet_path_bake692.dart').read_text();g=(lib/'puppet_docks.dart').read_text()
    for t in ["p.raw['physics_only']==true&&(p.raw['physics']==null||p.raw['dynamic_deformation']!=true)","else if(path.raw['physics_only']==true)delta=List<double>.filled(spec.coordinateCount,0.0)"]:
      self.assertIn(t,n)
    self.assertLess(n.index('delta=pathPhysics690(path,delta)'),n.index("else if(path.raw['physics_only']==true)"))
    for t in ['physics721=false','Connected Physics required','Unbaked supported Path required',"!driverIds.contains(b['node'])", "if(driverIds.contains(node['uuid']))node['physics_only']=true",'Bake key pose mismatch','PuppetDocument.parse(candidate.encode())']:
      self.assertIn(t,b)
    self.assertIn('bakePath692(physics721:true)',g);self.assertIn('物理実演の結果は元の非線形変形と一致する保証はありません',g)
if __name__=='__main__':unittest.main(verbosity=2)
