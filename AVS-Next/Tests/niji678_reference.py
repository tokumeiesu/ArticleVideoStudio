"""Reference checks against the supplied nijiexpose source, not Dart execution."""
import unittest, zipfile, math, random
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def combine(method,items):
    total=weights=0.
    active=False
    for w,v in items:
        if v is None:continue
        active=True
        if method=='WeightedSum':total+=w*v;weights+=w
        elif method=='WeightedMul':
            if w:total*=w*v
        elif method=='Ordered' and w>weights:total=v;weights=w
    if not active:return None
    return total/weights if method=='WeightedSum' and weights>0 else total
class Test(unittest.TestCase):
    def test_methods(self):
        self.assertEqual(combine('WeightedSum',[(1,-2),(3,2)]),1)
        self.assertEqual(combine('WeightedMul',[(1,-2),(3,2)]),0)
        self.assertEqual(combine('Ordered',[(1,-2),(3,2)]),2)
        self.assertEqual(combine('Ordered',[(1,-2),(1,2)]),-2)
        self.assertEqual(combine('WeightedSum',[(1,None),(3,2)]),2)
        self.assertIsNone(combine('WeightedSum',[(1,None)]))
    def test_random_weighted_mean(self):
        r=random.Random(678)
        for _ in range(2000):
            items=[(r.uniform(.01,3),r.uniform(-2,2)) for _ in range(r.randrange(1,15))]
            want=math.fsum(w*v for w,v in items)/math.fsum(w for w,v in items)
            self.assertAlmostEqual(combine('WeightedSum',items),want,places=12)
            self.assertEqual(combine('Ordered',items),max(items,key=lambda x:x[0])[1])
            self.assertEqual(combine('WeightedMul',items),0)
    def test_wiring(self):
        s=(ROOT/'Flutter/lib/niji_session607.dart').read_text();live=(ROOT/'Flutter/lib/niji_live607.dart').read_text()
        for token in ('binding_map','depth>8','--remaining<0','_sample(item,','_smooth[path]','if(!active)return null','ax.normalized(sampled)','sum*=w*src','w>weightSum','ratioSources','!_admitted[i]'):
            self.assertIn(token,s)
        for token in ('session.sources.toSet()','source.session.ratioSources.firstWhere','source.session.compoundCount','session.evaluate({...signals,...trackingSignals696},dt,events:_eventKeys,time:now/1000000)'):
            self.assertIn(token,live)
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijiexpose-main.zip') as z:
            s=z.read('nijiexpose-main/native/src/tracking/package.cpp').decode()
            for token in ('"binding_map"','"WeightedSum","WeightedMul","Ordered"','float sum=0,weightSum=0','sum*=item.weight*src','if(item.weight>weightSum)','sum/=weightSum'):
                self.assertIn(token,s)
if __name__=='__main__':unittest.main(verbosity=2)
