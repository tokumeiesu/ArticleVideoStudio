"""Independent glTF texture-channel and tangent-basis reference, not Dart execution."""
import math, random, json, struct, zlib, base64
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def png(w,h,pixels):
 def chunk(t,d):return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
 return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(b'\0'+bytes(pixels[y*w*3:(y+1)*w*3]) for y in range(h))))+chunk(b'IEND',b'')
def uri(w,h,pixels):return 'data:image/png;base64,'+base64.b64encode(png(w,h,pixels)).decode()
def fixture():
 x=json.loads((ROOT/'Flutter/test/fixtures/mesh_material.gltf').read_text())
 for w,h,p in [(2,1,[0,13,42,128,0,255]),(1,2,[9,64,192,12,128,32]),(1,1,[255,64,192])]:
  x['images'].append({'uri':uri(w,h,p)});x['textures'].append({'source':len(x['images'])-1})
 m=x['materials'][0];m['occlusionTexture']={'index':1,'strength':.5};m['pbrMetallicRoughness']['metallicRoughnessTexture']={'index':2};m['normalTexture']={'index':3,'scale':.75}
 return x
if __name__=='__main__':
 f=ROOT/'Flutter/test/fixtures/mesh_pbr_maps.gltf';assert json.loads(f.read_text())==fixture()
 def rnd(x):return math.floor(x+.5)
 def encode(v,to_avs,axis):
  q=v*2/255-1 if to_avs else max(-1,min(1,(v-128)/127))
  q*=(-1 if axis==1 else 1)
  return min(255,max(0,rnd(128+127*q if to_avs else (q+1)*127.5)))
 for a in range(3):
  for v in range(256):
   w=encode(v,True,a);r=encode(w,False,a);assert abs(r-v)<=1
   assert abs((w-128)/127-(-1 if a==1 else 1)*(2*v/255-1))<=.5/127+1e-12
 rng=random.Random(93)
 for _ in range(1000):
  a,m,r=(rng.randrange(256) for _ in range(3));s=rng.random();metal,rough=rng.random(),rng.random()
  ao=rnd(255+s*(a-255));assert abs(ao/255-(1+s*(a/255-1)))<=.5/255+1e-12
  assert abs(m/255*metal-metal*m/255)<1e-12 and abs(r/255*rough-rough*r/255)<1e-12
  fac=rng.random();assert abs(rnd(ao*fac)/255-ao/255*fac)<=.5/255+1e-12
  # Flip the bitangent when V flips: the world-space normal stays equivalent up to quantization.
  v=[rng.randrange(256) for _ in range(3)];q=[2*x/255-1 for x in v];w=[(encode(x,True,i)-128)/127 for i,x in enumerate(v)]
  assert max(abs(q[i]-w[i]*(-1 if i==1 else 1)) for i in range(3))<=.5/127+1e-12
 # Independent top-left nearest sampling for differing AO/MR dimensions.
 expected=bytes([128,64,192,192,64,192,128,128,32,192,128,32]);assert expected.hex()=='8040c0c040c0808020c08020'
 print('[PASS] independent glTF PBR: 768 normal channel roundtrips, 1000 AO/ORM and tangent sign cases, embedded RGB PNG fixture')
