"""Independent byte/cache and PMDC bound reference tests, not Rust execution."""
import random, struct, unittest
from collections import OrderedDict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def f32(x):return struct.unpack('<f',struct.pack('<f',x))[0]
def bits(x):return struct.unpack('<I',struct.pack('<f',x))[0]
def bytes_of(key):return struct.pack('<%dI'%len(key),*key)
class Cache:
    def __init__(self,budget,limit):self.data=OrderedDict();self.budget=budget;self.limit=limit;self.cost=self.hits=self.misses=self.avoided=0
    def get(self,key):
        if key in self.data:
            self.data.move_to_end(key);self.hits+=1;self.avoided+=4*len(key);return self.data[key]
        self.misses+=1;value=bytes_of(key);cost=8*len(key)
        if cost<=self.budget and self.limit:
            while self.data and (self.cost+cost>self.budget or len(self.data)>=self.limit):self.cost-=8*len(self.data.popitem(last=False)[0])
            self.data[key]=value;self.cost+=cost
        return value
class Test(unittest.TestCase):
    def test_exact_buffers(self):
        rng=random.Random(712);posed=Cache(8*1024*1024,512);uniform=Cache(2*1024*1024,512);total=draws=0
        parts=[[(f32(rng.uniform(-1,1)),f32(rng.uniform(-1,1)),f32(rng.random())) for _ in range(100+i*8)] for i in range(20)]
        matrices=[[f32(rng.uniform(-1,1)) for _ in range(848)] for _ in range(20)]
        for frame in range(256):
            i=frame%20;parts[i][0]=(f32(rng.random()),-0.,1.);matrices[i][0]=f32(rng.random())
            for j,(p,m) in enumerate(zip(parts,matrices)):
                mode=j%11;threshold=None if j%3 else f32(.5 if frame%7 else .25)
                vals=[x for a,b,c in p for x in (a,b,c if mode in (4,7) or threshold is None else threshold)]
                u=m.copy();u[11]=float(mode)
                if mode in (4,7) and threshold is not None:u[18]=threshold
                for cache,values in ((posed,vals),(uniform,u)):
                    expected=struct.pack('<%df'%len(values),*values);self.assertEqual(cache.get(tuple(map(bits,values))),expected);total+=len(expected);self.assertLessEqual(cache.cost,cache.budget)
                draws+=1
        self.assertGreater(posed.hits,0);self.assertGreater(uniform.hits,0)
        print('draws',draws,'total payload bytes',total,'buffer hits',posed.hits+uniform.hits,'avoided upload payload bytes',posed.avoided+uniform.avoided)
    def test_eviction(self):
        c=Cache(16,2);a=c.get((0,));b=c.get((0x80000000,));self.assertNotEqual(a,b);self.assertIs(a,c.get((0,)));c.get((7,));self.assertNotIn((0x80000000,),c.data);self.assertEqual(b,b'\0\0\0\x80');c.get((1,2,3));self.assertEqual(c.cost,16);self.assertEqual(len(c.data),2)
    def test_pmdc_bounds(self):
        rng=random.Random(36);old_visits=new_visits=vertices=0
        for _ in range(500):
            n=rng.randint(1,150);p=[(f32(rng.uniform(-4,4)),f32(rng.uniform(-4,4))) for _ in range(n)];terms=[(rng.randrange(n),f32(rng.uniform(-4,4)),f32(rng.uniform(-4,4)),f32(rng.random())) for _ in range(rng.randint(1,36))]
            def add(b,i,x,y,w):
                for k,t in enumerate((x,y)):b[k]=f32(b[k]+abs(f32(f32(t-p[i][k])*w)))
            a=[[abs(x),abs(y)] for x,y in p];b=[v.copy() for v in a]
            for i in range(n):
                for j,x,y,w in terms:
                    if i==j:add(a[i],i,x,y,w)
            for j,x,y,w in terms:add(b[j],j,x,y,w)
            self.assertEqual(a,b);self.assertEqual(any(x>f32(4.0001) for v in a for x in v),any(x>f32(4.0001) for v in b for x in v));old_visits+=n*len(terms);new_visits+=len(terms);vertices+=n
        print('PMDC vertices',vertices,'old term visits',old_visits,'new term visits',new_visits)
    def test_wiring(self):
        s=(ROOT/'Core/avs_core/src/gpu_puppet653.rs').read_text();c=(ROOT/'Core/avs_core/src/gpu_buffer_cache712.rs').read_text();r=(ROOT/'Core/avs_core/src/puppet_mesh653.rs').read_text()
        for token in ['posed712.get_or_create(posed_key','uniform712.get_or_create(&matrix_words','pose_words716(pose_scratch716,vertices,grid[3],threshold)','uniform_words716(affine,grid,&lattice,&wide_lattice,large695,threshold)','let mut make_draw=','POSED_BUDGET712','UNIFORM_BUDGET712','&m.large695','&p.large695']:self.assertIn(token,s)
        for token in ['get_mut(key)','Arc::clone(&entry.value)','key.len().saturating_mul(8)','self.bytes>self.budget-bytes','self.entries.len()>=self.limit','Arc::new(create(key))']:self.assertIn(token,c)
        self.assertIn('for t in terms.chunks_exact(4){let i=(t[3]*8192.) as usize;let p=&v[i]',r)
        self.assertNotIn('for (i,p) in v.iter().enumerate(){let mut bound=',r)
if __name__=='__main__':unittest.main(verbosity=2)
