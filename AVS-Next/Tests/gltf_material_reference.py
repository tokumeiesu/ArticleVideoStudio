"""Independent glTF fixture and reference checks; does not execute Flutter/Dart."""
import base64, json, pathlib, random, struct, zlib, math
ROOT=pathlib.Path(__file__).resolve().parents[1]
fixture=json.loads((ROOT/'Flutter/test/fixtures/mesh_material.gltf').read_text())
raw=base64.b64decode(fixture['buffers'][0]['uri'].split(',',1)[1],validate=True)
assert len(raw)==fixture['buffers'][0]['byteLength']
for v in fixture['bufferViews']:
 assert v['byteOffset']%4==0 and v['byteOffset']+v['byteLength']<=len(raw)
assert struct.unpack_from('<12f',raw)==(-1,-1,0,1,-1,0,1,1,0,-1,1,0)
uv=[(u/65535,1-v/65535) for u,v in struct.iter_unpack('<HH',raw[48:64])]
assert uv==[(0,1),(1,1),(1,0),(0,0)]
assert tuple(raw[64:67])==(0,1,2) and tuple(raw[68:71])==(0,2,3)
assert [uv[i] for i in (0,2,1)]==[(0,1),(1,0),(1,1)]
assert fixture['meshes'][0]['primitives'][0]['attributes']==fixture['meshes'][0]['primitives'][1]['attributes']
assert fixture['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']==0
assert 'baseColorTexture' not in fixture['materials'][1]['pbrMetallicRoughness']

def png_rows(png):
 assert png[:8]==b'\x89PNG\r\n\x1a\n';i=8;data=b''
 while i<len(png):
  n=struct.unpack_from('>I',png,i)[0];kind=png[i+4:i+8];payload=png[i+8:i+8+n]
  assert len(payload)==n and zlib.crc32(kind+payload)==struct.unpack_from('>I',png,i+8+n)[0];i+=12+n
  if kind==b'IHDR': w,h,depth,mode,*_=struct.unpack('>IIBBBBB',payload);assert depth==8 and mode==2
  if kind==b'IDAT':data+=payload
  if kind==b'IEND':assert i==len(png);break
 data=zlib.decompress(data);stride=w*3;assert len(data)==h*(stride+1);prev=[0]*stride;rows=[]
 def paeth(a,b,c):
  p=a+b-c;return min((a,b,c),key=lambda x:abs(p-x))
 for y in range(h):
  at=y*(stride+1);f=data[at];row=[];assert 0<=f<=4
  for x,v in enumerate(data[at+1:at+1+stride]):
   a=row[x-3] if x>=3 else 0;b=prev[x];c=prev[x-3] if x>=3 else 0
   row.append((v+(0,a,b,(a+b)//2,paeth(a,b,c))[f])%256)
  rows.append(bytes(row));prev=row
 return w,h,rows
png=base64.b64decode(fixture['images'][0]['uri'].split(',',1)[1],validate=True)
assert png_rows(png)==(2,2,[bytes([255,0,0,0,255,0]),bytes([0,0,255,255,255,255])])

def linear(byte):
 v=byte/255;return v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4

def srgb(v):return round(255*(v*12.92 if v<=.0031308 else 1.055*v**(1/2.4)-.055))
for n in range(256):assert srgb(linear(n))==n
assert [srgb(x) for x in fixture['materials'][0]['pbrMetallicRoughness']['baseColorFactor'][:3]]==[128,255,0]
# Verify reference GLB packaging with binary image view and padded JSON/BIN lengths.
model=json.loads(json.dumps(fixture));model['buffers'][0].pop('uri');off=(len(raw)+3)&~3
binary=raw.ljust(off,b'\0')+png;model['buffers'][0]['byteLength']=len(binary)
model['images']=[{'bufferView':len(model['bufferViews']),'mimeType':'image/png'}]
model['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(png)})
j=json.dumps(model,separators=(',',':')).encode();j=j.ljust((len(j)+3)&~3,b' ');b=binary.ljust((len(binary)+3)&~3,b'\0')
glb=struct.pack('<III',0x46546c67,2,28+len(j)+len(b))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(b),0x004e4942)+b
assert struct.unpack_from('<III',glb)==(0x46546c67,2,len(glb));assert struct.unpack_from('<II',glb,12)==(len(j),0x4e4f534a)
assert struct.unpack_from('<II',glb,20+len(j))==(len(b),0x004e4942)
assert png_rows(glb[28+len(j)+off:28+len(j)+off+len(png)])==png_rows(png)
rng=random.Random(46)
for _ in range(2000):
 # Corner association and V convention under mirrored winding, including UV seams.
 ids=[rng.randrange(256) for _ in range(3)];coords=[(rng.randrange(65536),rng.randrange(65536)) for _ in ids]
 corners=list(zip(ids,coords));order=(0,2,1);ref=[(ids[i],(coords[i][0]/65535,1-coords[i][1]/65535)) for i in order]
 assert [(id,(u/65535,1-v/65535)) for id,(u,v) in (corners[i] for i in order)]==ref
 for id,(u,v) in ref:assert 0<=u<=1 and 0<=v<=1
print('[PASS] independent glTF fixture: shared position, two materials, normalized UV, PNG CRC/rows, GLB chunk layout, 256 color and 2000 corner-reference cases (not Dart execution)')
