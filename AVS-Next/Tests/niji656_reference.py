"""PMB1 independent wire reference and source wiring, not Dart/Rust execution."""
import struct,random,json,unittest,math
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
V=[[-.5,.25,0,1,.5],[.5,.25,1,1,.5],[0,-.5,.5,0,.5]]
def pack(parts,w=320,h=180):
 out=bytearray(struct.pack('<4sIII',b'PMB1',w,h,len(parts)))
 for p in parts:
  v,m=p['vertices'],p['masks'];out+=struct.pack('<QIII',p['texture'],len(v),len(m),p['blend'])
  for x in v:out+=struct.pack('<5f',*x)
  for a in m:
   out+=struct.pack('<QIId',a['texture'] or 0,a['mode'],len(a['vertices']),a['threshold'])
   for x in a['vertices']:out+=struct.pack('<5f',*x)
 return bytes(out)
def unpack(b):
 pos=0;total=0;nm_total=0
 def read(fmt):
  nonlocal pos
  a=struct.unpack_from(fmt,b,pos);pos+=struct.calcsize(fmt);return a
 def geometry(n,empty=False):
  nonlocal total
  total+=n
  if n%3 or total>300000 or (not empty and not n) or n*20>len(b)-pos:raise ValueError('count')
  v=[read('<5f') for _ in range(n)]
  if any(not all(math.isfinite(x) for x in a) or max(abs(a[0]),abs(a[1]))>1e8 or not all(0<=x<=1 for x in a[2:]) for a in v):raise ValueError('vertex')
  return v
 magic,w,h,count=read('<4sIII')
 if magic!=b'PMB1' or not (320<=w<=1920 and w%16==0 and h==w//16*9 and count<=256):raise ValueError('header')
 parts=[]
 for _ in range(count):
  t,n,nm,blend=read('<QIII');nm_total+=nm
  if not t or nm>32 or nm_total>256 or blend not in [0,1,2,3,4,5,6,9,10,11,12,13]:raise ValueError('part')
  v=geometry(n);m=[]
  for _ in range(nm):
   mt,mode,n,threshold=read('<QIId')
   if mode>1 or not 0<=threshold<=1:raise ValueError('mask')
   m.append(dict(texture=mt or None,mode=mode,threshold=threshold,vertices=geometry(n,True)))
  parts.append(dict(texture=t,blend=blend,vertices=v,masks=m))
 if pos!=len(b):raise ValueError('tail')
 return parts
FIX=[dict(texture=0x123456789abc,blend=13,vertices=V,masks=[dict(texture=None,mode=1,threshold=.375,vertices=[]),dict(texture=2,mode=0,threshold=.625,vertices=V)])]
class Tests(unittest.TestCase):
 def test_fixture(self):
  b=pack(FIX);self.assertEqual(len(b),204);self.assertEqual(pack(unpack(b)),b);self.assertEqual(b[:16].hex(),'504d423140010000b400000001000000')
  fixture=(ROOT/'Tests/niji656_fixture.hex').read_text().strip();self.assertEqual(b.hex(),fixture)
 def test_random_roundtrip(self):
  rng=random.Random(656)
  for _ in range(1000):
   v=[[rng.uniform(-2,2),rng.uniform(-2,2),rng.random(),rng.random(),rng.random()] for _ in range(3*rng.randint(1,4))]
   p=[dict(texture=rng.randrange(1,2**63),blend=rng.choice([0,1,2,3,4,5,6,9,10,11,12,13]),vertices=v,masks=[dict(texture=None,mode=rng.randrange(2),threshold=rng.random(),vertices=v)])]
   b=pack(p);q=unpack(b);self.assertEqual(pack(q),b);self.assertEqual(q[0]['texture'],p[0]['texture']);self.assertLess(len(b),len(json.dumps(p).encode()))
 def test_malformed(self):
  b=pack(FIX)
  for i in range(len(b)):
   with self.assertRaises((ValueError,struct.error)):unpack(b[:i])
  for offset,value in [(0,0),(4,0),(12,257),(24,0xffffffff),(28,33),(32,256),(36,0x7fc00000)]:
   a=bytearray(b);struct.pack_into('<I',a,offset,value)
   with self.assertRaises((ValueError,struct.error)):unpack(a)
  with self.assertRaises(ValueError):unpack(b+b'\0')
 def test_wiring(self):
  d=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text();w=(ROOT/'Flutter/lib/puppet_mesh_wire656.dart').read_text();r=(ROOT/'Core/avs_core/src/puppet_mesh653.rs').read_text();f=(ROOT/'Core/avs_ffi/src/lib.rs').read_text()
  self.assertIn('PuppetMeshWire656.encode',d);self.assertNotIn('jsonEncode',d)
  for x in ['setFloat32','setFloat64','setUint64','Endian.little']:self.assertIn(x,w)
  for x in ['decode656(bytes)?','frame(input)','300000-self.vertices','trailing PMB1 bytes','valid_vertices(&v)']:self.assertIn(x,r)
  name='avs_next_puppet_mesh_frame656';self.assertIn(name,d);self.assertIn(name,f)
  for os in ['ios','macos']:self.assertIn('-Wl,-u,_'+name,(ROOT/f'Adapters/Apple/avs_native/{os}/avs_native.podspec').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
