"""Independent reference for borrowed pose words and fixed uniform layout.
Not execution of Rust/wgpu. Native unit tests are in the source modules.
"""
import random,struct,unittest
from pathlib import Path
from niji712_reference import Cache,bits,f32
ROOT=Path(__file__).resolve().parents[1]

def baseline(vertices, affine, grid, lattice, wide, large, threshold):
    mode=grid[3]
    pose=[x for v in vertices for x in (v[0],v[1],v[4] if mode in (4,7) or threshold is None else threshold)]
    g=grid.copy()
    if mode in (4,7) and threshold is not None:g[10]=threshold
    u=affine[:3]+[0.]+affine[3:]+[0.]+g+lattice+wide+large
    return struct.pack('<%df'%len(pose),*pose),struct.pack('<848f',*u)

def proposed(scratch, vertices, affine, grid, lattice, wide, large, threshold):
    scratch.clear()
    override=None if grid[3] in (4,7) else threshold
    for v in vertices:scratch.extend((bits(v[0]),bits(v[1]),bits(v[4] if override is None else override)))
    words=[0]*848
    for i,v in enumerate(affine[:3]+[0.]+affine[3:]+[0.]):words[i]=bits(v)
    words[8:24]=map(bits,grid)
    if grid[3] in (4,7) and threshold is not None:words[18]=bits(threshold)
    words[24:64]=map(bits,lattice);words[64:208]=map(bits,wide);words[208:848]=map(bits,large)
    return tuple(scratch),tuple(words)

class Tests(unittest.TestCase):
    def test_frames_and_key_admissions(self):
        rng=random.Random(716);scratch=[];pc=Cache(8*1024*1024,512);uc=Cache(2*1024*1024,512)
        def numbers(n):return [f32(rng.uniform(-1,1)) for _ in range(n)]
        fixtures=[]
        for i in range(16):
            v=[numbers(5) for _ in range(24+i*3)];v[0][0]=-0.;v[0][4]=-0.
            g=numbers(16);g[3]=float(i%11)
            fixtures.append((v,numbers(6),g,numbers(40),numbers(144),numbers(640)))
        total=draws=0
        for f in range(256):
            fixtures[f%16][0][0][1]=f32(rng.random())
            for j,fixture in enumerate(fixtures):
                cutoff=None if j%3 else (-1. if f%5 else 0.)
                p,u=proposed(scratch,*fixture,cutoff);expected=baseline(*fixture,cutoff)
                self.assertEqual(pc.get(p),expected[0]);self.assertEqual(uc.get(u),expected[1]);total+=sum(map(len,expected));draws+=1
        self.assertEqual(draws,4096);self.assertGreater(pc.hits,0);self.assertGreater(uc.hits,0)
        print('draws',draws,'bytes compared',total,'hits',pc.hits+uc.hits,'misses',pc.misses+uc.misses,'old per-draw key allocations',draws*2,'new persistent key admissions (upper bound)',pc.misses+uc.misses)
    def test_bit_pattern_and_empty(self):
        scratch=[];a=[-0.,1.,2.,3.,4.,5.];g=[0.]*16;l=[0.]*40;w=[0.]*144;x=[0.]*640
        for m in (0.,4.,7.,10.):
            g[3]=m
            for t in (None,0.,-0.,-1.):
                for v in ([],[[-0.,0.,1.,2.,-0.]]):
                    p,u=proposed(scratch,v,a,g,l,w,x,t);self.assertEqual((struct.pack('<%dI'%len(p),*p),struct.pack('<848I',*u)),baseline(v,a,g,l,w,x,t))
    def test_wiring(self):
        r=(ROOT/'Core/avs_core/src/gpu_puppet653.rs').read_text();c=(ROOT/'Core/avs_core/src/gpu_buffer_cache712.rs').read_text();s=(ROOT/'Core/avs_core/src/gpu_pose_stream716.rs').read_text()
        for token in ['pose_scratch716:Vec<u32>','pose_words716(pose_scratch716,vertices,grid[3],threshold)','uniform712.get_or_create(&matrix_words','drop(make_draw);\n  trim_pose716(pose_scratch716);']:self.assertIn(token,r)
        for token in ['HashMap<Box<[u32]>,Entry<T>>','key:&[u32]','get_mut(key)','key.len().saturating_mul(8)','Box::<[u32]>::from(key)','borrowed_scratch_does_not_mutate_key_or_payload']:self.assertIn(token,c)
        self.assertLess(c.index('get_mut(key)'),c.index('Box::<[u32]>::from(key)'))
        for token in ['scratch.clear();scratch.reserve','mode==4.||mode==7.','[u32;848]','scratch.capacity()>RETAIN_WORDS716','128*1024']:self.assertIn(token,s)
        self.assertNotIn('let mut posed_key=Vec::with_capacity',r);self.assertNotIn('let matrix_words:Vec<u32>',r)
if __name__=='__main__':unittest.main(verbosity=2)
