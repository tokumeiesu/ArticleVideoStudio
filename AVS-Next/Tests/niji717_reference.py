"""Independent admission/streaming reference; Dart tests are separate."""
import math, random, struct, unittest
from collections import OrderedDict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

# Geometry fixtures are immutable tuples, matching the frozen-only proof.
def fixture(mode, n=30):
    return (tuple((i/32.,i/64.,.5,.5,1.) for i in range(n)),tuple(range(n)),(1.,0.,-0.,0.,1.,0.),
            tuple([0.,0.,0.,float(mode)]+[0.]*12) if mode else None,
            (0.,)*40 if mode==2 else None,(0.,)*144 if 3<=mode<=8 else None,(0.,)*640 if mode>=9 else None)
def valid(g):
    v,i,r,a,l,w,b=g
    return (all(0<=j<len(v) for j in i) and len(r)==6 and all(math.isfinite(x) and abs(x)<=1e8 for x in r)
        and all(len(row)==5 and all(math.isfinite(x) for x in row) and max(map(abs,row[:2]))<=1e8 and all(0<=x<=1 for x in row[2:]) for row in v)
        and (a is None or len(a)==16 and all(math.isfinite(x) and abs(x)<=1e8 for x in a))
        and (l is not None)==(a is not None and a[3]==2) and (l is None or len(l)==40 and all(math.isfinite(x) and abs(x)<=4 for x in l))
        and (w is not None)==(a is not None and a[3] in range(3,9)) and (w is None or len(w)==144 and all(math.isfinite(x) and abs(x)<=4 for x in w))
        and (b is not None)==(a is not None and a[3] in (9,10)) and (b is None or len(b)==640 and all(math.isfinite(x) and abs(x)<=4 for x in b)))
class Validator:
    def __init__(self,budget=128): self.cache=OrderedDict();self.budget=budget;self.scans=0;self.hits=0
    def frame(self,draws,reuse=True):
        checked=set();total=0;size=16;out=[]
        for g,empty,frozen in draws:
            v,i,*_=g;n=len(v);k=len(i);key=id(g)
            if (not empty and not k) or k%3 or n>k:return None
            if reuse and frozen and (key in checked or key in self.cache):self.hits+=1
            else:
                self.scans+=1
                if not valid(g):return None
                if frozen:checked.add(key)
            total+=k;size+=n*20+k*4+(28 if empty else 24)
            if total>300000 or size>8*1024*1024:return None
            out.append(tuple(x is not None for x in g[3:]))
        if reuse:
            for g,_,frozen in draws:
                if frozen and self.budget:
                    self.cache.pop(id(g),None);self.cache[id(g)]=g
                    while len(self.cache)>self.budget:self.cache.popitem(last=False)
        return total,size,out

def old_bounds(parts):
    points=[p for part in parts for p in part]
    if not points:return None
    x0=x1=points[0][0];y0=y1=points[0][1]
    for x,y in points:x0=min(x0,x);x1=max(x1,x);y0=min(y0,y);y1=max(y1,y)
    return x0,x1,y0,y1

def streaming_bounds(parts):
    found=False;x0=x1=y0=y1=0.
    for part in parts:
        for x,y in part:
            if not found:x0=x1=x;y0=y1=y;found=True
            x0=min(x0,x);x1=max(x1,x);y0=min(y0,y);y1=max(y1,y)
    return (x0,x1,y0,y1) if found else None
class Tests(unittest.TestCase):
    def test_all_modes_and_repeated_masks(self):
        rng=random.Random(717);geos=[fixture(i) for i in range(11)];a=Validator();b=Validator();draws=0
        for frame in range(512):
            if frame%7==0:geos[frame%11]=fixture(frame%11,33)
            data=[(rng.choice(geos),j%3==0,True) for j in range(24)];draws+=len(data)
            self.assertEqual(a.frame(data),b.frame(data,False))
        self.assertEqual(a.scans+a.hits,draws);self.assertEqual(b.scans,draws)
        self.assertGreater(a.hits,10000)
        print('draw occurrences',draws,'reference scans',b.scans,'cached scans',a.scans,'reused',a.hits)
    def test_context_and_invalid(self):
        a=Validator(1);g=fixture(0);empty=fixture(0,0)
        self.assertIsNotNone(a.frame([(empty,True,True)]));self.assertIsNone(a.frame([(empty,False,True)]))
        self.assertIsNotNone(a.frame([(g,False,True)]));self.assertIsNotNone(a.frame([(g,False,True)]));self.assertEqual(a.hits,1)
        self.assertIsNotNone(a.frame([(empty,True,True)]));self.assertNotIn(id(g),a.cache)
        bad=(*g[:2],(float('nan'),)*6,*g[3:]);self.assertIsNone(a.frame([(bad,False,True)]));self.assertNotIn(id(bad),a.cache)
        huge=fixture(0,30000);self.assertIsNotNone(a.frame([(huge,False,True)]));self.assertIsNone(a.frame([(huge,False,True)]*11))
        mutable=list(g);self.assertIsNotNone(a.frame([(mutable,False,False)]));mutable[1]=(999,0,1);self.assertIsNone(a.frame([(mutable,False,False)]))
    def test_bounds(self):
        rng=random.Random(717);count=0
        for i in range(1000):
            p=[[(rng.uniform(-1e9,1e9),rng.uniform(-1e9,1e9)) for _ in range(rng.randrange(30))] for _ in range(rng.randrange(12))]
            a=old_bounds(p);b=streaming_bounds(p)
            self.assertEqual(None if a is None else struct.pack('<4d',*a),None if b is None else struct.pack('<4d',*b));count+=sum(map(len,p))
        print('bounds cases 1000, points',count)
    def test_wiring(self):
        s=(ROOT/'Flutter/lib/puppet_affine659.dart').read_text();r=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text()
        for token in ['Set<PuppetAffineGeometry659>.identity()','g._frozen710&&(checked717.contains(g)||(memo710?._entries.containsKey(g)??false))','if((!empty&&k==0)||k%3!=0||n>k)return false','if(g._frozen710)checked717.add(g)','total+=k;size+=n*20+k*4','++maskCount>256','m.length>32','if(size>8*1024*1024)return null','if(!g._frozen710||maxEntries<=0||cost>maxBytes)return null']:
            self.assertIn(token,s)
        self.assertLess(s.index('if((!empty&&k==0)'),s.index('if(reuse)'))
        self.assertIn('if(!found717)return parts.isEmpty?[]:null',r);self.assertIn('if(grid.raw[\'dynamic\']==true||same717())',r)
if __name__=='__main__':unittest.main(verbosity=2)
