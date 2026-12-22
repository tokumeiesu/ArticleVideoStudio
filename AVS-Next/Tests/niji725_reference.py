"""Independent float32 packet/rigid composition oracle; source wiring, not GPU execution."""
import math,random,unittest
from pathlib import Path
from niji666_reference import mul,inv,apply
from niji668_reference import f,shader,reference,transport
from niji688_reference import fp_transport
ROOT=Path(__file__).resolve().parents[1]

def plane_word(i,k):
    if i<120:return 0,24+5*i+k
    if i<145:return 1,16+5*(i-120)+k
    return 2,5*(i-145)+k

def pack(rows):
    if not 1<=len(rows)<=153:raise ValueError('pair count')
    planes=[[0.]*640,[0.]*144,[0.]*40]
    for i,row in enumerate(rows):
        for k,v in enumerate(row):
            p,j=plane_word(i,k);planes[p][j]=f(v)
    return planes

def unpack(planes,i):
    return [planes[p][j] for p,j in (plane_word(i,k) for k in range(5))]

def affine(r):
    a=r.uniform(-.65,.65);c,s=math.cos(a),math.sin(a)
    return [c,s,-s,c,r.uniform(-.12,.12),r.uniform(-.12,.12)]

class Tests(unittest.TestCase):
    def test_plane_boundaries(self):
        r=random.Random(725);samples=0
        for n in (1,119,120,121,144,145,146,152,153):
            rows=[]
            for _ in range(n):
                a=r.uniform(-3,3);rows.append([r.random(),r.uniform(-1,1),r.uniform(-1,1),math.cos(a),math.sin(a)])
            planes=pack(rows);occupied={plane_word(i,k) for i in range(n) for k in range(5)}
            self.assertEqual(len(occupied),n*5)
            for i,row in enumerate(rows):self.assertEqual(unpack(planes,i),list(map(f,row)));samples+=1
            for p,plane in enumerate(planes):
                for j,v in enumerate(plane):
                    if (p,j) not in occupied:self.assertEqual(v,0)
            self.assertEqual(planes[0][:24],[0.]*24);self.assertEqual(planes[1][:16],[0.]*16)
        for n in (0,154,2000):
            with self.assertRaises(ValueError):pack([[0,0,0,1,0]]*n)
        print('pair plane round-trip frames',samples)
    def test_nonrigid_separated_and_followed_by_rigid(self):
        r=random.Random(726);count=0;worst=0.
        for _ in range(500):
            n1,n2=r.randint(2,8),r.randint(2,8);s1,s2=bool(r.getrandbits(1)),bool(r.getrandbits(1))
            c1=[(i/(n1-1),r.uniform(-.15,.15)) for i in range(n1)];c2=[(i/(n2-1),r.uniform(-.15,.15)) for i in range(n2)]
            a,b=affine(r),affine(r);middle=[affine(r) for _ in range(r.randint(0,3))];suffix=[affine(r) for _ in range(r.randint(0,3))]
            m=a
            for stage in middle:m=mul(stage,m)
            m=mul(inv(b),m)
            out=b
            for stage in suffix:out=mul(stage,out)
            mf=list(map(f,m));of=list(map(f,out));c1f=[tuple(map(f,p)) for p in c1];c2f=[tuple(map(f,p)) for p in c2]
            for j in range(16):
                t,s=r.random(),r.random();h,k=r.uniform(-.15,.15),r.uniform(-.15,.15)
                theta=r.uniform(-3,3);u=(math.cos(theta),math.sin(theta));anchor=(r.uniform(-.3,.3),r.uniform(-.3,.3))
                # Sequential world-space reference, distinct input and output of second curve.
                q=apply(a,transport(*reference(c1,t,s1),h,k))
                for stage in middle:q=apply(stage,q)
                q=apply(inv(b),q);x,y=q[0]-anchor[0],q[1]-anchor[1]
                q=apply(b,transport(*reference(c2,s,s2),x*u[0]+y*u[1],-x*u[1]+y*u[0]))
                for stage in suffix:q=apply(stage,q)
                # Float32-emulated fused two-stage packet with composed matrices.
                p=fp_transport(*shader(c1f,f(t),s1),f(h),f(2*f((k+1)*.5)-1));p=apply(mf,p)
                x,y=f(p[0]-f(anchor[0])),f(p[1]-f(anchor[1]));ux,uy=map(f,u)
                p=fp_transport(*shader(c2f,f(s),s2),f(f(x*ux)+f(y*uy)),f(f(-x*uy)+f(y*ux)))
                p=apply(of,p);e=max(abs(a-b) for a,b in zip(p,q));self.assertLess(e,8e-6);worst=max(worst,e);count+=1
        print('separated/followed nonlinear pair samples',count,'max component difference',worst)
    def test_wiring_and_inspector(self):
        lib=ROOT/'Flutter/lib';core=ROOT/'Core/avs_core/src'
        for p,tokens in [(lib/'puppet_path_nested671.dart',['firstNonRigid725+1,lastNonRigid723','input725:source.matrix','rest725:pair724&&i==lastNonRigid723','preparedEvaluator725:evaluators725[path.index]','firstNonRigid725>=0&&leaf.vertices.length<=4000','fused723:fused']), (lib/'puppet_affine659.dart',['pair.input725??data.matrix','outMatrix=data.matrix','id<120?large:id<145?wide:extra725','meta[13]=vertices.length>120?1.0:0.0','lattice662:vertices.length>120?extra725:null','(v-expected[k]).abs()>5e-6']), (lib/'puppet_mesh653.dart',['c.pair724!.input725??c.matrix']), (core/'gpu_puppet653.wgsl',['if id<120u','if id<145u','affine659.lattice[j/4u][j%4u]','pair_word725(id,4u)']), (core/'puppet_mesh653.rs',['(121..=153).contains(&n)','validate_pair_extra725(g,&wide_lattices[large_blocks.len()],&lattices[large_blocks.len()],v.len())','w[16+a..].iter().chain(l[b..].iter())','!pair_frame725(f)'])]:
            text=p.read_text()
            for token in tokens:self.assertIn(token,text)
        text=(lib/'puppet_docks.dart').read_text();tools=text.split('Widget pathControls614()',1)[1].split('Widget gridCanvas613',1)[0];inspector=text.split('List<Widget> pathPhysicsInspector690()',1)[1].split('final inspector=',1)[0]
        self.assertNotIn('DropdownButton<bool>(value:spec.spline',tools);self.assertLess(inspector.index("Text('Auto-Physics'"),inspector.index('DropdownButton<bool>(value:spec.spline'));self.assertLess(inspector.index('DropdownButton<bool>(value:spec.spline'),inspector.index("labelText:'Physics Type'"))
if __name__=='__main__':unittest.main(verbosity=2)
