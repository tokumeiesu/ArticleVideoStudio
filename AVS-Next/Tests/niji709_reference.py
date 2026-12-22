"""Independent reference for ordered welding gather and cache contract; not Dart execution."""
import random,struct,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def f(x):return struct.unpack('<f',struct.pack('<f',x))[0]
def apply(base,terms,indexed):
    groups={}
    if indexed:
        for i,q,w in terms:groups.setdefault(i,[]).append((i,q,w))
    out=[];visits=0
    for i,p in enumerate(base):
        p=list(map(f,p));a=p[:]
        for j,q,w in groups.get(i,[]) if indexed else terms:
            visits+=1
            if i!=j:continue
            for k in range(2):a[k]=f(a[k]+f(f(f(q[k])-p[k])*f(w)))
        out.append(a)
    return out,visits
class Test(unittest.TestCase):
    def test_ordered_gather(self):
        rng=random.Random(709);samples=old=new=0
        for _ in range(500):
            n=rng.randint(1,160);m=rng.randint(1,160)
            base=[[rng.uniform(-.03,.03) for _ in range(2)] for _ in range(n)]
            terms=[(rng.randrange(n),[rng.uniform(-.03,.03) for _ in range(2)],rng.random()) for _ in range(m)]
            a,x=apply(base,terms,False);b,y=apply(base,terms,True)
            self.assertEqual(a,b);self.assertEqual(x,n*m);self.assertEqual(y,m)
            samples+=n;old+=x;new+=y
        print('Welding reference vertices',samples,'old term visits',old,'indexed term visits',new)
    def test_key_boundary(self):
        def key(chunks):return tuple(tuple(struct.pack('<d',x) for x in chunk) for chunk in chunks)
        self.assertNotEqual(key([[1,2],[3]]),key([[1],[2,3]]));self.assertNotEqual(key([[0.]]),key([[-0.]]))
        rng=random.Random(1709);hits=0
        for _ in range(1000):
            chunks=[[rng.random() for _ in range(6)] for _ in range(9)];stored=key(chunks)
            self.assertEqual(stored,key([x[:] for x in chunks]));hits+=1
            i=rng.randrange(9);j=rng.randrange(6);chunks[i][j]+=1
            self.assertNotEqual(stored,key(chunks))
        print('Exact key reference matches / mutations',hits)
    def test_wiring(self):
        for name,terms in {'puppet_gpu_memo709.dart':['Float64List.fromList','retainedScalars+cost>maxScalars','old.matches(chunks)','PuppetAffineGeometry659.frozen710','a[j].isNegative!=b[j].isNegative'],'puppet_mesh653.dart':["memo('weld'","memo('grid'","memo('grid2'","memo('grid3'","memo('curve'","memo('rigid-path'","memo('affine'",'gpuMemo709.clear()','...curveKey(c.parent688!)','count+=g.indices.length'],'puppet_weld_gpu694.dart':['byVertex709.putIfAbsent(local,()=>[]).add(n)','for(final j in byVertex709[entry.value]','(ax-ex).abs()>5e-6']}.items():
            source=(ROOT/'Flutter/lib'/name).read_text()
            for term in terms:self.assertIn(term,source)
if __name__=='__main__':unittest.main(verbosity=2)
