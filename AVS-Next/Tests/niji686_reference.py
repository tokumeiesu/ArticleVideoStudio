"""Independent CPU/float32 PMDA layout simulation; not an actual GPU run."""
import math,random,unittest
from pathlib import Path
from niji660_reference import old,inverse
from niji674_reference import f,axis,blend,clip,flat
ROOT=Path(__file__).resolve().parents[1]

def add(a,b):return tuple(f(x+y) for x,y in zip(a,b))
def decode(block,dims):
    prior=None
    for level,(nx,ny) in enumerate(dims):
        start=28*level
        values=[tuple(block[start+8+2*i:start+10+2*i]) for i in range(nx*ny)]
        if level:
            ax,ay=dims[level-1];at=84+20*(level-1);p=start-28
            values=[add(v,blend(block[p:p+ax],block[p+4:p+4+ay],prior,*block[at+2*i:at+2*i+2])) for i,v in enumerate(values)]
        prior=values
    return prior
class Test(unittest.TestCase):
    def test_three_level_float32(self):
        rng=random.Random(686);count=0;worst=0
        for _ in range(1200):
            axes=[([-10]+([rng.uniform(-7,7)] if rng.randrange(2) else [])+[10],[-10]+([rng.uniform(-7,7)] if rng.randrange(2) else [])+[10]) for i in range(3)]
            matrices=[]
            for i in range(3):
                t=rng.uniform(-.8,.8);a,b=rng.uniform(.5,1.7),rng.uniform(.5,1.7)
                matrices.append([a*math.cos(t),a*math.sin(t),-b*math.sin(t),b*math.cos(t),rng.uniform(-3,3),rng.uniform(-3,3)])
            dims=[(len(x),len(y)) for x,y in axes];block=[0.]*144;prior=None
            for level,((ax,ay),m) in enumerate(zip(axes,matrices)):
                rest=[(x,y) for y in ay for x in ax];delta=[(rng.uniform(-2,2),rng.uniform(-2,2)) for _ in rest];start=level*28
                block[start:start+len(ax)]=axis(ax);block[start+4:start+4+len(ay)]=axis(ay)
                block[start+8:start+8+2*len(delta)]=flat([clip(m,v) for v in delta])
                if level:
                    x,y=axes[level-1];g=matrices[level-1];dynamic=bool(rng.randrange(2));sample=[(a+u,b+v) if dynamic else (a,b) for (a,b),(u,v) in zip(rest,delta)];at=84+20*(level-1)
                    for i,(a,b) in enumerate(sample):
                        sx,sy=inverse(g,m[0]*a+m[2]*b+m[4],m[1]*a+m[3]*b+m[5]);block[at+2*i]=f(max(0,min(1,(sx-x[0])/(x[-1]-x[0]))));block[at+2*i+1]=f(max(0,min(1,(sy-y[0])/(y[-1]-y[0]))))
                    inherited=old(x,y,g,m,sample,rest,flat(prior));prior=[(u+a-x0,v+b-y0) for (u,v),(a,b),(x0,y0) in zip(delta,inherited,rest)]
                else:prior=delta
            gpu=decode(block,dims);ref=[clip(matrices[-1],v) for v in prior]
            if max(abs(a-b) for p,q in zip(gpu,ref) for a,b in zip(p,q))>1e-6:continue
            for _ in range(8):
                x,y=f(rng.random()),f(rng.random());ax,ay=axes[-1];p=blend(axis(ax),axis(ay),gpu,x,y);q=blend(axis(ax),axis(ay),ref,x,y);err=max(abs(a-b) for a,b in zip(p,q));worst=max(worst,err);self.assertLess(err,1.1e-6);count+=1
        self.assertGreater(count,9400);print('PMDA simulated leaf samples:',count,'max clip delta:',worst)
    def test_constant_and_mixed_dimensions(self):
        b=[0.]*144;dims=[(3,2),(2,3),(3,3)]
        for level,(nx,ny) in enumerate(dims):
            start=level*28;b[start:start+nx]=[i/(nx-1) for i in range(nx)];b[start+4:start+4+ny]=[i/(ny-1) for i in range(ny)];b[start+8:start+8+2*nx*ny]=[.125,-.25]*(nx*ny)
            if level:b[84+20*(level-1):84+20*(level-1)+2*nx*ny]=[.5,.5]*(nx*ny)
        self.assertEqual(decode(b,dims),[(.375,-.75)]*9)
    def test_wiring(self):
        checks={'Flutter/lib/puppet_nested_gpu686.dart':['start=level*28','at=84+(level-1)*20+i','geo.lattice662![8+i]'], 'Flutter/lib/puppet_mesh653.dart':['PuppetNestedGpu686.build','root631(pre,grand)==grand'], 'Flutter/lib/puppet_affine659.dart':['nested686?0x41444d50'], 'Core/avs_core/src/puppet_mesh653.rs':['b"PMDA"','invalid PMDA sample table','invalid PMDA dimensions'], 'Core/avs_core/src/gpu_puppet653.wgsl':['nested_three686','nested_point674(21u,i)','nested_point674(26u,i)','grid_u.w==6.0']}
        for name,tokens in checks.items():
            for t in tokens:self.assertIn(t,(ROOT/name).read_text(),name)
if __name__=='__main__':unittest.main()
