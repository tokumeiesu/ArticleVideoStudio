"""Independent float32 shader emulation and upstream/source wiring, not GPU execution."""
import random, struct, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def f(v): return struct.unpack('<f',struct.pack('<f',v))[0]
def gather(base,terms):
    out=[]
    for i,p in enumerate(base):
        xy=list(map(f,p))
        for j,q,w in terms:
            if f(j/8192)==f(i/8192):
                for k in range(2): xy[k]=f(xy[k]+f(f(f(q[k])-f(p[k]))*f(w)))
        out.append(xy)
    return out
class Test(unittest.TestCase):
    def test_gather_dense_and_disjoint(self):
        rng=random.Random(694);count=0;worst=0.
        for _ in range(2000):
            n=rng.randrange(1,19);m=rng.randrange(1,7)
            a=[[rng.uniform(-.06,.06) for k in range(2)] for i in range(n+2)]
            b=[[rng.uniform(-.06,.06) for k in range(2)] for j in range(m+2)]
            w=rng.random();pairs=[(i,rng.randrange(m)) for i in range(n)]
            ta=[(i,b[j],1-w) for i,j in pairs];tb=[(j,a[i],w) for i,j in pairs]
            aa=[v[:] for v in a];bb=[v[:] for v in b]
            for i,j in pairs:
                for k in range(2):
                    goal=w*a[i][k]+(1-w)*b[j][k];aa[i][k]=goal;bb[j][k]+=goal-b[j][k]
            for got,expected in [(gather(a,ta),aa),(gather(b,tb),bb)]:
                for p,q in zip(got,expected):
                    err=max(abs(x-y) for x,y in zip(p,q));worst=max(worst,err);self.assertLess(err,5e-6);count+=1
            self.assertEqual(gather(a,ta)[-1],list(map(f,a[-1])))
        print('PMDC simulated vertex samples:',count,'max clip delta:',worst)
    def test_affine_commutes(self):
        rng=random.Random(1694)
        for _ in range(1000):
            # Different part-local frames; the common clip projection is affine.
            a,b=[rng.uniform(-5,5) for _ in range(2)],[rng.uniform(-5,5) for _ in range(2)]
            w=rng.random();cx,cy=rng.uniform(-4,4),rng.uniform(-4,4);s=rng.uniform(.1,4)
            def clip(v): return [(v[0]-cx)*s/384,-(v[1]-cy)*s/216]
            expected=clip([w*a[k]+(1-w)*b[k] for k in range(2)])
            got=gather([clip(a)],[(0,clip(b),1-w)])[0]
            self.assertLess(max(abs(x-y) for x,y in zip(got,expected)),5e-6)
    def test_wiring(self):
        checks={'Flutter/lib/puppet_welding673.dart':['record(a.index,(i,bv[j*2],bv[j*2+1],1-w))','record(b.index,(j,av[i*2],av[i*2+1],w))','terms.length<6000'], 'Flutter/lib/puppet_pose606.dart':['weldSource694:pose.document,weldTerms694:terms'], 'Flutter/lib/puppet_weld_gpu694.dart':['terms.length > capacity','encoded.addAll([f(a), f(b), f(w), f(local / 8192)])','boundX > 4','(ax - ex).abs() > 5e-6'], 'Flutter/lib/puppet_mesh653.dart':['PuppetWeldGpu694.build','weldSource694:pose.weldSource694'], 'Flutter/lib/puppet_affine659.dart':['weld694?0x43444d50','hasWeld694'], 'Core/avs_core/src/puppet_mesh653.rs':['b"PMDC"','invalid PMDC vertex index','invalid PMDC precision bound','invalid PMDC terms'], 'Core/avs_core/src/gpu_puppet653.wgsl':['@builtin(vertex_index) vertex_index:u32','clip+=(term.xy-original)*term.z','grid_u.w==8.0'], 'Core/avs_core/src/gpu_puppet653.rs':['pass.draw_indexed(0..n,0,0..1)','pass.draw_indexed(0..*n,0,0..1)']}
        for file,terms in checks.items():
            for t in terms:self.assertIn(t,(ROOT/file).read_text())
if __name__=='__main__':unittest.main(verbosity=2)
