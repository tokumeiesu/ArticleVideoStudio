"""Source admission and independent direct post-filter translation reference."""
import math,random,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
 def test_direct_post_transport(self):
    rng=random.Random(689)
    for _ in range(1000):
        # For a translated nondegenerate rest curve, the old tangent frame
        # cancels. Child keys must be included before transport.
        a=(rng.uniform(-20,20),rng.uniform(-20,20));b=(a[0]+rng.uniform(1,10),a[1]+rng.uniform(1,10))
        p=(rng.uniform(-30,30),rng.uniform(-30,30));child=(rng.uniform(-5,5),rng.uniform(-5,5));shift=(rng.uniform(-10,10),rng.uniform(-10,10))
        d=(b[0]-a[0],b[1]-a[1]);length=math.hypot(*d);u=(d[0]/length,d[1]/length);v=(-u[1],u[0]);t=min(1,max(0,sum((p[i]-a[i])*u[i] for i in range(2))/length))
        center=tuple(a[i]+t*d[i] for i in range(2));q=tuple(p[i]+child[i]-center[i] for i in range(2));along=sum(q[i]*u[i] for i in range(2));normal=sum(q[i]*v[i] for i in range(2));result=tuple(center[i]+shift[i]+u[i]*along+v[i]*normal for i in range(2))
        self.assertLess(math.dist(result,tuple(p[i]+child[i]+shift[i] for i in range(2))),1e-10)
 def test_wiring(self):
    for file,tokens in {'puppet_path614.dart':['directDynamicScope689','switchDynamic689',"r['dynamic_deformation']=enabled", "r['physics']!=null"], 'puppet_path_nested671.dart':["p.raw['dynamic_deformation']==true"], 'puppet_pose606.dart':['for(final dynamicMode in [false,true])','directDynamicScope689(posed,path.index)'], 'niji_live_rig641.dart':['directDynamicScope689(doc,p.index)'], 'puppet_keys609.dart':['directDynamicScope689(doc,part)'],'puppet_docks.dart':['Dynamic mode(slow)','PuppetPath614.switchDynamic689']}.items():
        for token in tokens:self.assertIn(token,(ROOT/'Flutter/lib'/file).read_text())
if __name__=='__main__':unittest.main()
