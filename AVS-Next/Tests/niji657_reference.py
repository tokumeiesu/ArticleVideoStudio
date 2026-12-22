"""Independent PMB2 reference; does not execute Dart or Rust."""
import random,struct,math,unittest
from pathlib import Path
from collections import OrderedDict
ROOT=Path(__file__).resolve().parents[1]
V=[[-.5,.25,0,1,.5],[.5,.25,1,1,.5],[0,-.5,.5,0,.5],[-.5,-.5,0,0,.5]]
TRI=[V[i] for i in [0,1,2,0,2,3]]
def indexed(v):
 d={};unique=[];idx=[]
 for a in v:
  b=struct.pack('<5f',*a)
  if b not in d:d[b]=len(unique);unique.append(b)
  idx.append(d[b])
 return unique,idx
def geom(v):
 u,i=indexed(v);return len(u),len(i),b''.join(u)+struct.pack('<'+'I'*len(i),*i)
def packet(v=TRI):
 n,k,g=geom(v);return struct.pack('<4sIIIQIIII',b'PMB2',320,180,1,1,n,k,2,13)+g+struct.pack('<QIIId',0,1,0,0,.375)+struct.pack('<QIIId',2,0,n,k,.625)+g
def decode(b):
 at=0;total=0
 def read(f):
  nonlocal at
  out=struct.unpack_from(f,b,at);at+=struct.calcsize(f);return out
 def geometry(n,k,empty=False):
  nonlocal total
  total+=k
  if (not empty and not k) or k%3 or total>300000 or n>k or n*20+k*4>len(b)-at:raise ValueError('counts')
  v=[read('<5f') for _ in range(n)];idx=[read('<I')[0] for _ in range(k)]
  if any(not all(math.isfinite(x) for x in a) or max(abs(a[0]),abs(a[1]))>1e8 or not all(0<=x<=1 for x in a[2:]) for a in v) or any(i>=n for i in idx):raise ValueError('geometry')
  return v,idx
 magic,w,h,p=read('<4sIII')
 if magic!=b'PMB2' or not (320<=w<=1920 and w*9==h*16 and p<=256):raise ValueError('header')
 result=[];total_masks=0
 for _ in range(p):
  t,n,k,m,blend=read('<QIIII');total_masks+=m
  if not t or m>32 or total_masks>256 or blend not in [0,1,2,3,4,5,6,9,10,11,12,13]:raise ValueError('part')
  v,i=geometry(n,k);masks=[]
  for _ in range(m):
   t,mode,n,k,threshold=read('<QIIId')
   if mode>1 or not 0<=threshold<=1:raise ValueError('mask')
   masks.append(geometry(n,k,True))
  result.append((v,i,masks))
 if at!=len(b):raise ValueError('tail')
 return result
class Tests(unittest.TestCase):
 def test_fixture(self):
  b=packet();self.assertEqual(b.hex(),(ROOT/'Tests/niji657_fixture.hex').read_text().strip());v,i,m=decode(b)[0];self.assertEqual(i,[0,1,2,0,2,3]);self.assertEqual(len(v),4);self.assertEqual(m[0],([],[]));self.assertEqual(m[1],(v,i));self.assertEqual([v[x] for x in i],[tuple(x) for x in TRI])
 def test_random_reconstruction_and_uv_seams(self):
  rng=random.Random(657)
  for _ in range(1000):
   pool=[[rng.uniform(-2,2),rng.uniform(-2,2),rng.random(),rng.random(),rng.random()] for _ in range(rng.randrange(1,30))];a=[rng.choice(pool) for _ in range(3*rng.randrange(1,100))];v,i,_=decode(packet(a))[0]
   self.assertEqual(b''.join(struct.pack('<5f',*v[x]) for x in i),b''.join(struct.pack('<5f',*x) for x in a))
  a=[V[0],V[0][:2]+[1,1,.5],V[0]];self.assertEqual(indexed(a)[1],[0,1,0])
 def test_malformed(self):
  b=packet()
  for i in range(len(b)):
   with self.assertRaises((ValueError,struct.error)):decode(b[:i])
  for offset,value in [(0,0),(12,257),(24,0xffffffff),(28,0xffffffff),(32,33),(36,255),(40,0x7fc00000),(120,4)]:
   a=bytearray(b);struct.pack_into('<I',a,offset,value)
   with self.assertRaises((ValueError,struct.error)):decode(a)
  with self.assertRaises(ValueError):decode(b+b'\0')
 def test_cache_reference_and_wiring(self):
  cache=OrderedDict();budget=100; rng=random.Random(1)
  for _ in range(2000):
   key=tuple(rng.randrange(4) for _ in range(6));active={key}
   if key not in cache:
    while sum(len(k)*8 for k in cache)+len(key)*8>budget:cache.popitem(last=False)
    cache[key]=object()
   old=cache[key];cache.move_to_end(key);self.assertIs(cache[key],old);self.assertTrue(active<=cache.keys());self.assertLessEqual(sum(len(k)*8 for k in cache),budget)
  d=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text();w=(ROOT/'Flutter/lib/puppet_mesh_wire657.dart').read_text();r=(ROOT/'Core/avs_core/src/puppet_mesh653.rs').read_text();g=(ROOT/'Core/avs_core/src/gpu_puppet653.rs').read_text();f=(ROOT/'Core/avs_ffi/src/lib.rs').read_text()
  for x in ['PuppetMeshWire657.encode','PuppetMeshWire656.encode','avs_next_puppet_mesh_frame657']:self.assertIn(x,d)
  for x in ['getUint32','putIfAbsent','geometryData','Endian.little']:self.assertIn(x,w)
  for x in ['decode657(bytes)?','frame_indexed657','valid_geometry657','trailing PMB2 bytes']:self.assertIn(x,r)
  for x in ['draw_indexed','BufferUsages::INDEX','index_buffers657','INDEX_BUDGET657','used_indices.contains']:self.assertIn(x,g)
  self.assertEqual(g.count('pass.draw_indexed('),3);self.assertIn('avs_next_puppet_mesh_frame657',f)
  for os in ['ios','macos']:self.assertIn('-Wl,-u,_avs_next_puppet_mesh_frame657',(ROOT/f'Adapters/Apple/avs_native/{os}/avs_native.podspec').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
