"""Independent PMD extension/packet-layout model; does not execute Dart."""
import random, struct, unittest
from pathlib import Path
from collections import OrderedDict
from niji710_reference import fragment, reference
ROOT=Path(__file__).resolve().parents[1]
SIZES=(16,40,144,640)
STRIDES=tuple(x*4 for x in SIZES)
def mode(g):return int(g[1][0][3]) if g[1][0] else 0
def planes(geos):
    m=max(map(mode,geos),default=0)
    return (0 if m==0 else 1 if m==1 else 2 if m==2 else 3 if m<9 else 4),m

def plain(draws):return [(t,b,g[0],[(t,m,h,g[0]) for t,m,h,g in masks]) for t,b,g,masks in draws]
def flatten(draws):return [v for _,_,g,masks in draws for v in [g,*[a[3] for a in masks]]]
def old_packet(draws,w,h,token):
    top,body=reference(plain(draws),w,h,token);geos=flatten(draws);count,m=planes(geos)
    magic=b'PMD'+b'456789ABCDD'[m:m+1]
    result=magic+body[4:]
    for j in range(count):
        for g in geos:result+=struct.pack('<%df'%SIZES[j],*(g[1][j] or (0.,)*SIZES[j]))
    return top,result

class Cache:
    def __init__(self,limit=2*1024*1024,n=128):self.limit=limit;self.n=n;self.data=OrderedDict();self.cost=0;self.hits=0;self.avoided=0
    def get(self,g):
        key=id(g)
        if key in self.data:
            entry=self.data.pop(key);self.data[key]=entry;self.hits+=1;self.avoided+=sum(len(v) for v in entry[1][2] if v is not None);return entry[1]
        top,body=fragment(g[0]);ext=tuple(struct.pack('<%df'%len(v),*v) if v is not None else None for v in g[1]);value=(top,body,ext);cost=len(top)+len(body)+sum(len(v) for v in ext if v is not None)
        if cost<=self.limit and self.n>0:
            while self.data and (len(self.data)>=self.n or self.cost+cost>self.limit):self.cost-=self.data.popitem(last=False)[1][2]
            self.data[key]=(g,value,cost);self.cost+=cost
        return value
    def encode(self,draws,w,h,token):
        count,m=planes(flatten(draws));buffers=[bytearray(len(flatten(draws))*STRIDES[j]) for j in range(count)];top=[struct.pack('<4I',0x32424d50,320,180,len(draws))];body=[];slot=0
        def emit(g):
            nonlocal slot
            t,b,ext=self.get(g);top.append(t);body.append(b)
            for j,out in enumerate(buffers):
                if ext[j] is not None:out[slot*STRIDES[j]:(slot+1)*STRIDES[j]]=ext[j]
            slot+=1
        for t,b,g,masks in draws:
            top.append(struct.pack('<Q4I',t,len(g[0][1]),len(g[0][2]),len(masks),b));emit(g)
            for t,m,threshold,g in masks:top.append(struct.pack('<Q3Id',t,m,len(g[0][1]),len(g[0][2]),threshold));emit(g)
        # Recompute mode after loop (mask mode may shadow it).
        _,m=planes(flatten(draws));header=struct.pack('<4sQII',b'PMD'+b'456789ABCDD'[m:m+1],token,w,h)
        segments=[header,*body,*buffers];out=bytearray([255])*sum(map(len,segments));at=0
        for x in segments:out[at:at+len(x)]=x;at+=len(x)
        return b''.join(top),bytes(out)

def geo(rng,m,n=3):
    def values(n):return tuple(-0. if i==0 else rng.uniform(-1,1) for i in range(n))
    a=list(values(16));a[3]=float(m)
    return ((values(6),tuple((rng.random(),rng.random(),rng.random(),rng.random(),rng.random()) for _ in range(n)),tuple(range(n))), (tuple(a) if m else None,values(40) if m==2 else None,values(144) if 3<=m<=8 else None,values(640) if m>=9 else None))

class Test(unittest.TestCase):
    def test_all_formats(self):
        rng=random.Random(711);memo=Cache();geos=[geo(rng,i) for i in range(11)];total=0;seen=set()
        for i in range(512):
            m=i%11
            if i%7==0:geos[m]=geo(rng,m,6)
            allowed=geos[:m+1];draws=[(1,0,allowed[-1],[(0,1,.5,allowed[0])])]
            draws.extend((j+2,j%3,rng.choice(allowed),[(0,0,.25,rng.choice(allowed)),(2,1,.75,allowed[-1])]) for j in range(5));rng.shuffle(draws)
            w,h=(320,180) if i%2 else (640,360)
            a=memo.encode(draws,w,h,i+1);b=old_packet(draws,w,h,i+1);self.assertEqual(a,b);total+=sum(map(len,a));seen.add(a[1][:4]);self.assertLessEqual(memo.cost,memo.limit)
        self.assertEqual(seen,{b'PMD'+bytes([c]) for c in b'456789ABCD'});self.assertGreater(memo.avoided,0)
        print('512 frames, formats',len(seen),'total compared bytes',total,'extension serialization avoided',memo.avoided,'fragment hits',memo.hits)
    def test_budget(self):
        rng=random.Random(7);a=geo(rng,0);b=geo(rng,10);memo=Cache(132+64+2560-1)
        memo.get(a);memo.get(b);self.assertEqual(memo.cost,132);self.assertEqual(len(memo.data),1);memo.get(a);self.assertEqual(memo.hits,1)
        memo=Cache(132+64+2560,1);memo.get(b);self.assertEqual(memo.cost,2756);memo.get(a);self.assertEqual(memo.cost,132)
    def test_wiring(self):
        s=(ROOT/'Flutter/lib/puppet_affine659.dart').read_text()
        for token in ['extensions711.fold<int>','ext.fold<int>','emitExtensions711(g,cached)','offset=slot*strides[j]','out.setRange(offset,offset+bytes.length,bytes)','grids.add(a)','wideLattices.add(w)','packetLength711','writePacket711(bytes,token)','if(bytes.length!=packetLength711)','if(out==null||v==null)continue']:
            self.assertIn(token,s)
        s=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text()
        for token in ['malloc<Uint8>(length)','split.writePacket711(ptr.asTypedList(length),lease.token)','_affine659(ptr,length)','finally{malloc.free(ptr);}']:self.assertIn(token,s)
if __name__=='__main__':unittest.main(verbosity=2)
