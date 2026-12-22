"""Independent binary-layout equivalence tests, not Dart execution."""
import random, struct, unittest
from collections import OrderedDict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def fragment(g):
    rows,verts,idx=g
    top=b''.join(struct.pack('<IIffI',0,0,v[2],v[3],0) for v in verts)+struct.pack('<'+'I'*len(idx),*idx)
    body=struct.pack('<6f',*rows)+b''.join(struct.pack('<3f',v[0],v[1],v[4]) for v in verts)
    return top,body

def reference(draws,w,h,token):
    t=bytearray(struct.pack('<4I',0x32424d50,320,180,len(draws)))
    d=bytearray(struct.pack('<IQII',0x34444d50,token,w,h))
    def geom(g):
        rows,verts,indices=g
        d.extend(struct.pack('<6f',*rows))
        for x,y,u,v,a in verts:
            t.extend(struct.pack('<5f',0,0,u,v,0));d.extend(struct.pack('<3f',x,y,a))
        for i in indices:t.extend(struct.pack('<I',i))
    for tex,blend,g,masks in draws:
        t.extend(struct.pack('<Q4I',tex,len(g[1]),len(g[2]),len(masks),blend));geom(g)
        for tex,mode,threshold,g in masks:
            t.extend(struct.pack('<Q3Id',tex,mode,len(g[1]),len(g[2]),threshold));geom(g)
    return bytes(t),bytes(d)

class Memo:
    def __init__(self,limit=2*1024*1024,n=128):self.entries=OrderedDict();self.cost=0;self.hits=0;self.avoided=0;self.limit=limit;self.n=n
    def get(self,g):
        k=id(g)
        if k in self.entries:
            _,v=self.entries.pop(k);self.entries[k]=(g,v);self.hits+=1;self.avoided+=sum(map(len,v));return v
        v=fragment(g);size=sum(map(len,v))
        if size<=self.limit and self.n>0:
            while self.entries and (len(self.entries)>=self.n or self.cost+size>self.limit):self.cost-=sum(map(len,self.entries.popitem(last=False)[1][1]))
            self.entries[k]=(g,v);self.cost+=size
        return v
    def encode(self,draws,w,h,token):
        t=[struct.pack('<4I',0x32424d50,320,180,len(draws))];d=[struct.pack('<IQII',0x34444d50,token,w,h)]
        def geom(g):a,b=self.get(g);t.append(a);d.append(b)
        for tex,blend,g,masks in draws:
            t.append(struct.pack('<Q4I',tex,len(g[1]),len(g[2]),len(masks),blend));geom(g)
            for tex,mode,threshold,g in masks:
                t.append(struct.pack('<Q3Id',tex,mode,len(g[1]),len(g[2]),threshold));geom(g)
        return b''.join(t),b''.join(d)

class Test(unittest.TestCase):
    def test_fragment_reuse(self):
        rng=random.Random(710);memo=Memo();geos=[]
        def geo(n):return (tuple(rng.uniform(-1,1) for _ in range(6)),tuple((rng.uniform(-1,1),rng.uniform(-1,1),rng.random(),rng.random(),rng.random()) for _ in range(n)),tuple(range(n)))
        for _ in range(24):geos.append(geo(rng.randrange(1,65)*3))
        geos.append(((-0.,0.,0.,0.,0.,1.),(),()))
        total=0
        for i in range(512):
            if i%4==0:geos[i%24]=geo(rng.randrange(1,65)*3)
            draws=[(j+1,j%3,geos[j],[(j+2,j%2,.25,geos[(j+1)%25]),(0,1,.5,geos[-1])]) for j in rng.sample(range(24),8)]
            w,h=(320,180) if i%2 else (640,360)
            a=memo.encode(draws,w,h,i+1);b=reference(draws,w,h,i+1);self.assertEqual(a,b);total+=sum(map(len,b))
        self.assertGreater(memo.hits,0);self.assertLessEqual(memo.cost,memo.limit)
        print('Independent packet comparisons 512; total bytes',total,'fragment hits',memo.hits,'avoided serialization bytes',memo.avoided)
    def test_budget(self):
        memo=Memo(132,1);a=((1.,0.,0.,0.,1.,0.),((0.,0.,0.,0.,1.),)*3,(0,1,2));b=(a[0],a[1],(2,1,0));memo.get(a);memo.get(b);memo.get(a);self.assertEqual(memo.hits,0);self.assertEqual(memo.cost,132);self.assertEqual(len(memo.entries),1)
    def test_source_wiring(self):
        for name,terms in {'puppet_affine659.dart':['PuppetAffineGeometry659._frozen','List<double>.unmodifiable(v)','if(!g._frozen710)return null','Map<PuppetAffineGeometry659,_AffineFragment710>.identity()','topologyBytes.setRange(at','bodyBytes.setRange(dy','Uint8List.fromList(topology)','retainedBytes+fragment.cost>maxBytes','if(size>8*1024*1024)return null','if(++maskCount>256'], 'puppet_gpu_memo709.dart':['PuppetAffineGeometry659.frozen710(geometry)'],'puppet_mesh653.dart':['parts,memo710:memo710'],'puppet_frame647.dart':['memo710:_packetMemo710','_packetMemo710.clear()']}.items():
            s=(ROOT/'Flutter/lib'/name).read_text();
            for term in terms:self.assertIn(term,s)
if __name__=='__main__':unittest.main(verbosity=2)
