"""Independent float32 shader model and CPU quaternion reference. No GPU execution."""
import unittest,random,math
from pathlib import Path
import numpy as np
from niji628_reference import qaxis,apply
ROOT=Path(__file__).resolve().parents[1]

def reference(p,sources,k,linear):
    ranked=[]
    for ident,(h,t,q,tr,w,ds,off,radius) in enumerate(sources):
        v=np.array([p[0],p[1],p[2]*ds+off]);d=v-h;a=t-h;ll=a@a
        r=d-a*(np.clip(d@a/ll,0,1) if ll>=1e-12 else 0);d2=r@r
        score=w*(max(0,1-math.sqrt(d2)/radius) if linear else math.exp(-d2/radius**2))
        delta=np.array(apply(q,d))+tr-d
        if score>0:ranked.append((score,ident,delta[:2]))
    ranked=sorted(ranked,key=lambda x:(-x[0],x[1]))[:k];total=sum(a[0] for a in ranked)
    return sum((a[2]*(a[0]/total) for a in ranked),np.zeros(2))

def shader(p,sources,k,linear):
    p=np.asarray(p,dtype=np.float32);scores=np.zeros(k,np.float32);deltas=np.zeros((k,2),np.float32)
    for h,t,q,tr,w,ds,off,radius in sources:
        matrix=np.array([apply(q,v) for v in np.eye(3)]).T-np.eye(3)
        h,t,m,tr,settings=map(lambda v:np.asarray(v,dtype=np.float32),(h,t,matrix,tr,[w,ds,off,radius]));w,ds,off,radius=settings
        v=np.array([p[0],p[1],p[2]*ds+off],np.float32);d=v-h;a=t-h;ll=a@a
        r=d-a*(np.clip(d@a/ll,np.float32(0),np.float32(1)) if ll>=1e-12 else np.float32(0));d2=r@r
        w=w*(max(np.float32(0),np.float32(1)-np.sqrt(d2)/radius) if linear else np.exp(-d2/(radius*radius)))
        shift=(m@d+tr)[:2]
        for j in range(k):
            if w>scores[j]:
                old=scores[j];old_delta=deltas[j].copy();scores[j]=w;deltas[j]=shift;w=old;shift=old_delta
    total=np.sum(scores,dtype=np.float32)
    return np.sum(deltas*(scores/total)[:,None],axis=0,dtype=np.float32) if total>0 else np.zeros(2,np.float32)

class Test(unittest.TestCase):
    def test_random_float32(self):
        rng=random.Random(672);accepted=0;fallback=0
        for i in range(1000):
            sources=[]
            for j in range(1+i%8):
                h=np.array([rng.uniform(-15,15) for _ in range(3)]);t=h+np.array([2.,4.,1.]);q=qaxis((1,2,3),rng.uniform(-2,2));tr=np.array([rng.uniform(-5,5) for _ in range(3)])
                sources.append((h,t,q,tr,rng.random(),rng.uniform(.5,2),rng.uniform(-2,2),rng.uniform(2,20)))
            p=[rng.uniform(-20,20) for _ in range(3)];k=1+i%4;linear=i%2==0
            cpu=reference(p,sources,k,linear);gpu=shader(p,sources,k,linear)
            if np.all(np.abs(cpu-gpu)<=1e-5+np.abs(cpu)*1e-6):accepted+=1
            else:fallback+=1
        self.assertGreater(accepted,950);print('GPU float32 candidates accepted',accepted,'CPU fallback',fallback)
    def test_tie_and_zero(self):
        h=np.zeros(3);t=np.array([0,10,0]);q=(1,0,0,0)
        a=(h,t,q,np.array([3.,2.,0]),1.,1.,0.,10.);b=(h,t,q,np.array([-3.,-2.,0]),1.,1.,0.,10.)
        np.testing.assert_allclose(shader([0,2,0],[a,b],1,True),[3,2]);np.testing.assert_allclose(shader([0,2,0],[a,b],2,True),[0,0]);np.testing.assert_allclose(shader([100,2,0],[a,b],2,True),[0,0])
    def test_wiring(self):
        def read(p):return (ROOT/p).read_text()
        self.assertIn('dispatch_workgroups',read('Core/avs_core/src/gpu_skin672.rs'))
        self.assertIn('writeGpu672',read('Flutter/lib/puppet_docks.dart'))
        dart=read('Flutter/lib/puppet_skin628.dart');self.assertIn('Isolate.run',dart);self.assertIn('return candidate;',dart);self.assertIn('return out;',dart)
        for p in ['ios','macos']:self.assertIn('_avs_next_depth_skin672',read(f'Adapters/Apple/avs_native/{p}/avs_native.podspec'))
        self.assertIn('avs_next_depth_skin672',read('Core/avs_ffi/src/lib.rs'))
if __name__=='__main__':unittest.main()
