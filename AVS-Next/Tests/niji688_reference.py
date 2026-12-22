"""Independent numerical PMDB emulation and source wiring, not GPU execution."""
import random, math, unittest
from pathlib import Path
from niji668_reference import shader, reference, transport, f, add, mul
ROOT=Path(__file__).resolve().parents[1]
def fp_transport(p,d,a,b):
    u=mul(d,f(1/math.sqrt(f(f(d[0]*d[0])+f(d[1]*d[1])))))
    return add(add(p,mul(u,a)),mul((-u[1],u[0]),b))
def affine(q,m,fp=False):
    if fp:return tuple(f(f(f(m[i]*q[0])+f(m[i+1]*q[1]))+m[i+2]) for i in (0,3))
    return tuple(m[i]*q[0]+m[i+1]*q[1]+m[i+2] for i in (0,3))
class Tests(unittest.TestCase):
    def test_nested_float32(self):
        rng=random.Random(688);count=0;worst=0
        for _ in range(1200):
            pn,cn=rng.randrange(2,9),rng.randrange(2,9);ps,cs=bool(rng.randrange(2)),bool(rng.randrange(2))
            p=[(i/(pn-1),rng.uniform(-.12,.12)) for i in range(pn)]
            m=[.75,rng.uniform(-.1,.1),-.2,rng.uniform(-.1,.1),.75,.1]
            frames=[(i/(cn-1),rng.uniform(-.015,.015),rng.uniform(-.015,.015)) for i in range(cn)]
            c=[affine(transport(*reference(p,t,ps),a,b),m) for t,a,b in frames]
            pp=[tuple(map(f,v)) for v in p];mf=list(map(f,m));cf=[affine(fp_transport(*shader(pp,f(t),ps),f(a),f(b)),mf,True) for t,a,b in frames]
            for _ in range(5):
                t,a,b=rng.random(),rng.uniform(-.15,.15),rng.uniform(-.15,.15)
                pos,d=reference(c,t,cs);posf,df=shader(cf,f(t),cs)
                if math.hypot(*d)<.05 or math.hypot(*df)<.05:continue
                expected=transport(pos,d,a,b);actual=fp_transport(posf,df,f(a),f(2*f((b+1)*.5)-1))
                err=max(abs(x-y) for x,y in zip(expected,actual));worst=max(worst,err);self.assertLess(err,1e-5);count+=1
        self.assertGreater(count,5900);print('PMDB samples:',count,'max normalized delta:',worst)
    def test_wiring(self):
        checks={'Flutter/lib/puppet_path_nested671.dart':['parent688:grand','parent688:parent688'], 'Flutter/lib/puppet_affine659.dart':['nestedPath688(leaf,data,parent','??leaf','meta[3]=7','0x42444d50','block.setRange(40,48'], 'Core/avs_core/src/gpu_puppet653.wgsl':['path_nested688(position.x)','curve_array688(child','grid_u.w==7.0'], 'Core/avs_core/src/puppet_mesh653.rs':['b"PMDB"','invalid PMDB dimensions','invalid PMDB frame'], 'Core/avs_core/src/gpu_pose_stream716.rs':['mode==4.||mode==7.||mode==11.||mode==12.{None}else{threshold}','override_opacity.unwrap_or(v[4])','grid[3]==4.||grid[3]==7.','grid[10]=threshold.unwrap_or(grid[10])'], 'Core/avs_core/src/gpu_puppet653.rs':['pose_words716(pose_scratch716,vertices,grid[3],threshold)','uniform_words716(affine,grid,&lattice,&wide_lattice,large695,threshold)']}
        for file,tokens in checks.items():
            for token in tokens:self.assertIn(token,(ROOT/file).read_text())
if __name__=='__main__':unittest.main()
