"""Three-stage PMDB layout and independent CPU vs shader-f32 reference.
Does not execute WGSL or Dart/Rust production code."""
import math, random, unittest
from pathlib import Path
from niji668_reference import f, shader, reference, transport
from niji688_reference import affine, fp_transport
ROOT=Path(__file__).resolve().parents[1]

def encode(grand, frames1, frames2, m1, m2):
    b=[0.]*144
    for i,p in enumerate(grand):b[48+2*i:50+2*i]=p
    for i,p in enumerate(frames1):b[64+3*i:67+3*i]=p
    for i,p in enumerate(frames2):b[16+3*i:19+3*i]=p
    for offset,m in [(88,m1),(40,m2)]:b[offset:offset+8]=[*m[:3],0.,*m[3:],0.]
    return list(map(f,b))

def decode(b, ng, np, nc, flags):
    g=[tuple(b[j:j+2]) for j in range(48,48+2*ng,2)]
    def stage(src,n,start,row,s):
        m=b[row:row+3]+b[row+4:row+7]
        return [affine(fp_transport(*shader(src,b[j],s),b[j+1],b[j+2]),m,True) for j in range(start,start+3*n,3)]
    return stage(stage(g,np,64,88,flags[0]),nc,16,40,flags[1])

class Tests(unittest.TestCase):
    def test_three_stage_packet_arithmetic(self):
        rng=random.Random(722);worst=0.;count=0
        for _ in range(700):
            ng,np,nc=[rng.randrange(2,9) for _ in range(3)]
            flags=[bool(rng.randrange(2)) for _ in range(3)]
            grand=[(i/(ng-1),rng.uniform(-.12,.12)) for i in range(ng)]
            def frames(n):return [(i/(n-1),rng.uniform(-.02,.02),rng.uniform(-.02,.02)) for i in range(n)]
            a,b=frames(np),frames(nc)
            def matrix():return [.8,rng.uniform(-.08,.08),-.12,rng.uniform(-.08,.08),.8,.04]
            m1,m2=matrix(),matrix()
            parent=[affine(transport(*reference(grand,t,flags[0]),x,y),m1) for t,x,y in a]
            child=[affine(transport(*reference(parent,t,flags[1]),x,y),m2) for t,x,y in b]
            buf=encode(grand,a,b,m1,m2)
            actual=decode(buf,ng,np,nc,flags)
            for _ in range(8):
                t,x,y=rng.random(),rng.uniform(-.12,.12),rng.uniform(-.12,.12)
                p,d=reference(child,t,flags[2]);q,e=shader(actual,f(t),flags[2])
                if min(math.hypot(*d),math.hypot(*e))<.05:continue
                expected=transport(p,d,x,y);res=fp_transport(q,e,f(x),f(2*f((y+1)*.5)-1))
                err=max(abs(i-j) for i,j in zip(expected,res));worst=max(worst,err);self.assertLess(err,2e-5);count+=1
        print('three-stage samples:',count,'max normalized difference:',worst)
        self.assertGreater(count,5500)
    def test_layout(self):
        b=encode([(0,0),(1,0)],[(0,0,0),(1,0,0)],[(0,0,0),(1,0,0)],[1,0,0,0,1,0],[1,0,0,0,1,0])
        self.assertEqual(len(b),144);self.assertEqual(decode(b,2,2,2,[False]*3),[(0.,0.),(1.,0.)]);self.assertFalse(any(b[96:]));self.assertFalse(any(b[52:64]));self.assertFalse(any(b[70:88]))
    def test_wiring(self):
        for path,tokens in {'Flutter/lib/puppet_path_nested671.dart':['parent688:grand','parent688:parent688'], 'Flutter/lib/puppet_affine659.dart':['thirdPath722(two','??two','meta[13]=grand.points.length','meta[14]=grand.spline','block.setRange(88,96','(z-expected[k]).abs()>5e-6'], 'Core/avs_core/src/gpu_puppet653.wgsl':['let gn=u32(affine659.grid_23.y)','let j=64u+3u*i','wide_lattice[22].xyz','curve_array688(child'], 'Core/avs_core/src/puppet_mesh653.rs':['invalid PMDB third stage frame','invalid PMDB reserved metadata','b[96..]','pmd_b_third_stage_bounds722']}.items():
            s=(ROOT/path).read_text()
            for token in tokens:self.assertIn(token,s)
if __name__=='__main__':unittest.main(verbosity=2)
