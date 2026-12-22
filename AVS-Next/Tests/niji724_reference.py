"""Independent normalized two-filter float32 emulation and packet contract; not actual GPU execution."""
import math, random, unittest
from pathlib import Path
from niji668_reference import f, shader, reference, transport, sub
from niji688_reference import fp_transport, affine
ROOT=Path(__file__).resolve().parents[1]

def dot(a,b):return f(f(a[0]*b[0])+f(a[1]*b[1]))
def encode(c1,c2,m,rest):
    w=[0.]*144;b=[0.]*640
    for i,p in enumerate(c1):w[2*i:2*i+2]=p
    for i,p in enumerate(c2):b[2*i:2*i+2]=p
    b[16:24]=[*m[:3],0.,*m[3:],0.]
    for i,r in enumerate(rest):b[24+5*i:29+5*i]=r
    return list(map(f,w)),list(map(f,b))
def decode(w,b,n1,n2,s1,s2,i,v):
    c1=[tuple(w[j:j+2]) for j in range(0,n1*2,2)]
    c2=[tuple(b[j:j+2]) for j in range(0,n2*2,2)]
    q=fp_transport(*shader(c1,v[0],s1),v[1],f(2*v[2]-1))
    t,x,y,ux,uy=b[24+5*i:29+5*i]
    r=sub(affine(q,b[16:19]+b[20:23],True),(x,y))
    return fp_transport(*shader(c2,t,s2),dot(r,(ux,uy)),dot(r,(-uy,ux)))

class Tests(unittest.TestCase):
    def test_two_independent_curve_filters(self):
        rng=random.Random(724);count=0;worst=0.
        for _ in range(600):
            n1,n2=rng.randrange(2,9),rng.randrange(2,9);s1,s2=bool(rng.randrange(2)),bool(rng.randrange(2))
            c1=[(i/(n1-1),rng.uniform(-.18,.18)) for i in range(n1)]
            c2=[(i/(n2-1),rng.uniform(-.18,.18)) for i in range(n2)]
            m=[.65,rng.uniform(-.15,.15),-.1,rng.uniform(-.15,.15),.7,.05]
            frames=[];rest=[];expected=[]
            for i in range(12):
                t,h,k=rng.random(),rng.uniform(-.2,.2),rng.uniform(-.2,.2)
                u=rng.uniform(-2,2);ux,uy=math.cos(u),math.sin(u)
                s=rng.random();x,y=rng.uniform(-.3,.3),rng.uniform(-.3,.3)
                q=affine(transport(*reference(c1,t,s1),h,k),m);r=(q[0]-x,q[1]-y)
                expected.append(transport(*reference(c2,s,s2),r[0]*ux+r[1]*uy,-r[0]*uy+r[1]*ux))
                frames.append((t,h,(k+1)*.5));rest.append((s,x,y,ux,uy))
            w,b=encode(c1,c2,m,rest)
            for i,v in enumerate(frames):
                actual=decode(w,b,n1,n2,s1,s2,i,tuple(map(f,v)))
                e=max(abs(x-y) for x,y in zip(actual,expected[i]));worst=max(worst,e);self.assertLess(e,5e-6);count+=1
        print('paired filter samples',count,'max normalized component error',worst)
    def test_layout_and_bounds(self):
        w,b=encode([(0,0),(1,0)],[(0,0),(1,0)],[1,0,0,0,1,0],[(.5,.5,0,1,0)]*120)
        self.assertEqual((len(w),len(b)),(144,640));self.assertFalse(any(b[624:]));self.assertEqual(decode(w,b,2,2,False,False,119,(.5,.2,.5)),(.699999988079071,0.0))
    def test_wiring(self):
        checks={'Flutter/lib/puppet_path_nested671.dart':['pair724&&i==firstNonRigid725','PuppetPathPair724(PuppetCurveTransport668(first.points,first.spline,middle,first.frames),rest725!,input725:source.matrix,'], 'Flutter/lib/puppet_mesh653.dart':['curveKey(c.pair724!.first)','c.pair724!.rest'], 'Flutter/lib/puppet_affine659.dart':['if(pair!=null)return pair','meta[3]=11','24+id*5','(v-expected[k]).abs()>5e-6','a[3]==11'], 'Core/avs_core/src/gpu_puppet653.wgsl':['path_pair724(vertex_index','24u+5u*id','dot(r,u)','grid_u.w==11.0'], 'Core/avs_core/src/gpu_pose_stream716.rs':['mode==11.','grid[3]==11.'], 'Core/avs_core/src/puppet_mesh653.rs':['invalid PMDD pair data','invalid PMDD pair frame','invalid PMDD pair metadata','pair_count725(&g,v.len())']}
        for file,tokens in checks.items():
            for token in tokens:self.assertIn(token,(ROOT/file).read_text())
    def test_prepared_and_edit_wiring(self):
        p=(ROOT/'Flutter/lib/puppet_path_nested671.dart').read_text()
        self.assertIn('prepared724[path.index]=spec.displaced(delta)',p)
        self.assertIn('prepared724:prepared724[path.index]',p)
        self.assertLess(p.index('delta=pathPhysics690(path,delta)'),p.index('prepared724[path.index]=spec.displaced(delta)'))
        self.assertIn('samples724.putIfAbsent((t,u)',(ROOT/'Flutter/lib/puppet_path614.dart').read_text())
        dock=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        self.assertIn("final active=editable&&!testing&&!meshPan609&&keyError==null&&part.raw['physics_only']!=true;",dock)
        self.assertIn("editable:active&&key!=null&&(PuppetPathNested671.root(doc,part.index)==part.index||PuppetPathNested671.mixedScope708(doc,part.index))",dock)
if __name__=='__main__':unittest.main(verbosity=2)
