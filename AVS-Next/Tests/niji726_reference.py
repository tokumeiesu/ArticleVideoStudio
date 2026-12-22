"""Independent triple curve/packet oracle (not native or Flutter execution)."""
import math, random, unittest
from pathlib import Path
from niji668_reference import f, shader, reference, transport
from niji688_reference import fp_transport, affine
from niji724_reference import dot
ROOT=Path(__file__).resolve().parents[1]

def address(i,k):
    return (0,10*i+k) if i<64 else (1,64+10*(i-64)+k) if i<72 else (2,10*(i-72)+k)

def pack(controls,maps,records):
    if not 1<=len(records)<=76:raise ValueError('count')
    p=[[0.]*640,[0.]*144,[0.]*40]
    for j,c in enumerate(controls):
        for k,v in enumerate(c):p[1][j*16+2*k:j*16+2*k+2]=map(f,v)
    for j,m in enumerate(maps):p[1][48+8*j:56+8*j]=map(f,[*m[:3],0.,*m[3:],0.])
    for i,r in enumerate(records):
        for k,v in enumerate(r):
            b,a=address(i,k);p[b][a]=f(v)
    return p

def decode(p,counts,splines,i,v):
    w=p[1];c=[[(w[j*16+2*k],w[j*16+2*k+1]) for k in range(n)] for j,n in enumerate(counts)]
    q=fp_transport(*shader(c[0],v[0],splines[0]),v[1],f(2*v[2]-1))
    for j in range(2):
        h=48+8*j;q=affine(q,w[h:h+3]+w[h+4:h+7],True)
        t,x,y,ux,uy=[p[b][a] for b,a in (address(i,5*j+k) for k in range(5))]
        r=f(q[0]-x),f(q[1]-y)
        q=fp_transport(*shader(c[j+1],t,splines[j+1]),dot(r,(ux,uy)),dot(r,(-uy,ux)))
    return q

class Tests(unittest.TestCase):
    def test_planes(self):
        rng=random.Random(726);samples=0
        for n in [1,63,64,65,71,72,73,75,76]:
            records=[[rng.random() for _ in range(10)] for i in range(n)]
            p=pack([[(0,0),(1,0)]]*3,[[1,0,0,0,1,0]]*2,records)
            seen=set()
            for i,r in enumerate(records):
                for k,v in enumerate(r):
                    b,a=address(i,k);self.assertNotIn((b,a),seen);seen.add((b,a));self.assertEqual(p[b][a],f(v));self.assertFalse(b==1 and a<64)
                samples+=1
            for b,plane in enumerate(p):
                for a,v in enumerate(plane):
                    if (b,a) not in seen and not (b==1 and a<64):self.assertEqual(v,0)
        for n in [0,77]:
            with self.assertRaises(ValueError):pack([],[],[[0]*10]*n)
        print('triple layout records',samples)
    def test_three_curves(self):
        rng=random.Random(72601);count=0;worst=0.
        for _ in range(320):
            counts=[rng.randrange(2,9) for j in range(3)];splines=[bool(rng.randrange(2)) for j in range(3)]
            c=[[(i/(n-1),rng.uniform(-.12,.12)) for i in range(n)] for n in counts]
            maps=[[.75,rng.uniform(-.1,.1),rng.uniform(-.1,.1),rng.uniform(-.1,.1),.75,rng.uniform(-.1,.1)] for j in range(2)]
            records=[];inputs=[];expected=[]
            for i in range(76):
                t,h,k=rng.random(),rng.uniform(-.12,.12),rng.uniform(-.12,.12);q=transport(*reference(c[0],t,splines[0]),h,k);rec=[]
                for j in range(2):
                    a=rng.uniform(-3,3);ux,uy=math.cos(a),math.sin(a);s,x,y=rng.random(),rng.uniform(-.25,.25),rng.uniform(-.25,.25)
                    rec.extend([s,x,y,ux,uy]);q=affine(q,maps[j]);r=q[0]-x,q[1]-y;q=transport(*reference(c[j+1],s,splines[j+1]),r[0]*ux+r[1]*uy,-r[0]*uy+r[1]*ux)
                records.append(rec);inputs.append(tuple(map(f,(t,h,(k+1)*.5))));expected.append(q)
            p=pack(c,maps,records)
            for i,v in enumerate(inputs):
                q=decode(p,counts,splines,i,v);err=max(abs(a-b) for a,b in zip(q,expected[i]));worst=max(worst,err);self.assertLess(err,5e-6);count+=1
        print('triple curve samples',count,'maximum normalized component error',worst)
    def test_wiring(self):
        checks={'Flutter/lib/puppet_path_nested671.dart':['thirdStart726','middleRest726=frames','prefixMap=','middleInput726:useTriple?first.matrix:null'],'Flutter/lib/puppet_affine659.dart':['pathTriple726(data,finalXY','unique.length>76','meta[3]=12','id<64?large:id<72?w:l','a[3]==12'],'Flutter/lib/puppet_mesh653.dart':['curveKey(c.pair724!.prefix726!)','c.pair724!.middleRest726!'],'Core/avs_core/src/gpu_puppet653.wgsl':['path_triple726(vertex_index','10u*id+k','grid_u.w==12.0','triple_word726(id,k+4u)'],'Core/avs_core/src/puppet_mesh653.rs':['invalid PMDD triple metadata','invalid PMDD triple count','invalid PMDD triple data','invalid PMDD triple extra frames'],'Core/avs_core/src/gpu_pose_stream716.rs':['mode==12.','grid[3]==12.'],'Flutter/lib/puppet_path_physics690.dart':['a=a-velocities[i]*spec.damping+(rest[i]-positions[i])*spec.restoration+spec.gravityVec']}
        for path,tokens in checks.items():
            text=(ROOT/path).read_text()
            for token in tokens:self.assertIn(token,text)
        p=(ROOT/'Flutter/lib/puppet_path614.dart').read_text();self.assertLess(p.index('if(same726(entry.key))'),p.index('final key=[spline?1.0:0.0'))
        self.assertIn('prefixSize+original.length',p)
if __name__=='__main__':unittest.main(verbosity=2)
