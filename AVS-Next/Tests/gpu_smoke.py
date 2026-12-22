#!/usr/bin/env python3
"""Actual FFI validation, optional hardware dispatch. Never marks GPU pass without dispatch."""
import argparse,ctypes as C,json,pathlib,platform,tempfile,struct,zlib,os
ROOT=pathlib.Path(__file__).resolve().parents[1]

def png(path,rgba):
 def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
 path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',2,2,8,6,0,0,0))+chunk(b'IDAT',zlib.compress((b'\0'+bytes(rgba)*2)*2))+chunk(b'IEND',b''))
def check(lib,hardware=False):
 lib.avs_next_gpu_frame.argtypes=[C.c_char_p,C.POINTER(C.c_uint8),C.c_uint32];lib.avs_next_gpu_frame.restype=C.c_void_p
 lib.avs_next_gpu_release.argtypes=[];lib.avs_next_gpu_release.restype=None
 lib.avs_next_free.argtypes=[C.c_void_p];lib.avs_next_free.restype=None
 def render(req,capacity,ok):
  out=(C.c_uint8*capacity)();C.memset(out,17,capacity);ptr=lib.avs_next_gpu_frame(json.dumps(req).encode(),out,capacity);assert ptr
  try:r=json.loads(C.string_at(ptr))
  finally:lib.avs_next_free(ptr)
  assert r['ok']==ok,r
  if not ok:assert all(x==17 for x in out)
  return r,bytes(out)
 t={'x':0,'y':0,'scale':1,'rotation':0,'opacity':1}
 render({'width':1025,'height':4,'layers':[{'path':'a.png','transform':t}]},64,False)
 render({'width':4,'height':4,'layers':[]},64,False)
 render({'width':4,'height':4,'layers':[{'path':'a.png','transform':t}]},63,False)
 print('[PASS] GPU FFI request/size rejection; no GPU dispatch in this check')
 if not hardware:return
 with tempfile.TemporaryDirectory() as tmp:
  a=pathlib.Path(tmp)/'red.png';b=pathlib.Path(tmp)/'green.png';png(a,[255,0,0,255]);png(b,[0,255,0,255])
  # 4x4 output; 2x2 source contain fit fills output, green shrunk to center 2x2.
  req={'width':4,'height':4,'layers':[{'path':str(a),'transform':t},{'path':str(b),'transform':{**t,'scale_x':0.5,'scale_y':0.5,'rotation':90,'opacity':0.5}}]}
  r,out=render(req,64,True);assert r['adapter'];assert 'Cpu' not in r['adapter'].split(' / ')[-1]
  for y in range(4):
   for x in range(4):
    p=out[(y*4+x)*4:(y*4+x+1)*4]
    if x in (1,2) and y in (1,2):assert all(abs(p[i]-v)<=1 for i,v in enumerate((128,128,0,255))),p
    else:assert p==bytes((255,0,0,255)),p
  r2,out2=render(req,64,True);assert out2==out
  assert r2['generation']==r['generation'] and r2['uploads']==r['uploads'] and r2['cache_hits']==r['cache_hits']+2
  assert r2['canvas_allocations']==r['canvas_allocations']
  # Force a distinct timestamp independently of filesystem clock granularity.
  before=b.stat().st_mtime_ns;png(b,[0,0,255,255]);os.utime(b,ns=(before+2_000_000_000,before+2_000_000_000))
  r3,out3=render(req,64,True);assert r3['uploads']==r2['uploads']+1 and out3!=out
  assert all(abs(out3[20+i]-v)<=1 for i,v in enumerate((128,0,128,255)))
  r4,_=render({**req,'width':6},96,True);assert r4['canvas_allocations']==r3['canvas_allocations']+1 and r4['uploads']==r3['uploads']
  lib.avs_next_gpu_release();lib.avs_next_gpu_release()
  r5,out5=render(req,64,True);assert r5['generation']!=r4['generation'] and r5['uploads']==2 and r5['cache_hits']==0 and out5==out3
  video={'width':32,'height':24,'layers':[{'path':str(ROOT/'Tests/avi-profile.avi'),'transform':t,'source_time':[0,30]}]}
  vr,v0=render(video,32*24*4,True);video['layers'][0]['source_time']=[1,30]
  vr1,v1=render(video,32*24*4,True);assert v0!=v1 and vr1['uploads']==vr['uploads']+1
  video['layers'][0]['source_time']=[0,30]
  vr2,v2=render(video,32*24*4,True);assert v2==v0 and vr2['cache_hits']==vr1['cache_hits']+1
  video['layers'][0]['source_time']=[0,0];render(video,32*24*4,False)
  avsv=pathlib.Path(tmp)/'vector.avsv';avsv.write_text(json.dumps({'schema':1,'shapes':[{'kind':'rectangle','x':0,'y':0,'w':0.5,'h':1,'rgba':[255,0,0,255]}]}))
  vector={'width':16,'height':9,'layers':[{'path':str(avsv),'transform':t}]}
  _,pixels=render(vector,16*9*4,True)
  for y in range(9):
   for x in range(16):assert pixels[(y*16+x)*4:(y*16+x+1)*4]==bytes([255 if x<8 else 0,0,0,255])
  curve=pathlib.Path(tmp)/'curve.avsv';curve.write_text(json.dumps({'schema':1,'shapes':[{'kind':'bezier','x':.25,'y':.25,'w':.5,'h':.5,'rgba':[255,0,0,128],'points':[[0,.5],[.33,.5],[.67,.5],[1,.5]],'stroke':12}]}))
  _,pixels=render({'width':960,'height':540,'layers':[{'path':str(curve),'transform':t}]},960*540*4,True)
  at=lambda x,y:pixels[(y*960+x)*4:(y*960+x+1)*4]
  assert abs(at(480,270)[0]-128)<=1 and at(480,270)[1:]==bytes([0,0,255]);assert at(480,280)==bytes([0,0,0,255])
  mesh=pathlib.Path(tmp)/'cube.avsm';mesh.write_text(json.dumps({'schema':1,'primitive':'cube','rotation':[0,0,0],'scale':[1,1,1],'rgb':[200,100,50]}))
  _,pixels=render({'width':960,'height':540,'layers':[{'path':str(mesh),'transform':t}]},960*540*4,True)
  assert pixels[:4]==bytes([0,0,0,255]);center=pixels[(270*960+480)*4:(270*960+480)*4+4];assert all(abs(a-b)<=1 for a,b in zip(center,[170,85,43,255])),center
  # Same front-facing cube: angle 30 preserves hard edges, full smooth varies lighting within a face.
  flat=pixels;doc=json.loads(mesh.read_text());req={'width':960,'height':540,'layers':[{'path':str(mesh),'transform':t}]}
  for angle in (30,180):
   doc['smooth_angle']=angle;mesh.write_text(json.dumps(doc));lib.avs_next_gpu_release()
   _,shaded=render(req,960*540*4,True)
   if angle==30:assert all(abs(a-b)<=1 for a,b in zip(flat,shaded))
   else:
    def pixel(x,y):return shaded[(y*960+x)*4:(y*960+x)*4+4]
    assert shaded!=flat and pixel(430,270)!=pixel(530,270)
    assert pixel(430,270)[3]==pixel(530,270)[3]==255
  print('[PASS] actual GPU smooth corner interpolation and angle hard edges')
  print('[PASS] actual AVSM depth rasterization -> GPU composition')
  # Texture corners on +Z cube face; V increases upwards, top-left texel red.
  doc.update(rgb=[255,255,255],smooth_angle=0,render={'perspective':False,'pitch':0,'yaw':0,'lightYaw':0,'lightPitch':0,'ambient':0,'unlit':True},uv=[[0,0] for _ in range(36)],texture={'width':2,'height':2,'rgb_hex':'ff000000ff000000ffffffff'})
  doc['uv'][24:30]=[[1,0],[1,1],[0,1],[1,0],[0,1],[0,0]]
  for perspective in (False,True):
   doc['render']['perspective']=perspective;mesh.write_text(json.dumps(doc));lib.avs_next_gpu_release()
   _,pixels=render(req,960*540*4,True)
   for x,y,expected in [(430,220,(255,0,0,255)),(530,220,(0,255,0,255)),(430,320,(0,0,255,255)),(530,320,(255,255,255,255))]:
    assert pixels[(y*960+x)*4:(y*960+x)*4+4]==bytes(expected)
  # Material-only override and global inheritance, different image dimensions.
  doc['render']['perspective']=False;doc['texture']={'width':1,'height':1,'rgb_hex':'ff0000'}
  doc['palette']={'slots':[{'rgb':[255,255,255],'specular':0,'roughness':.5,'emission':0,'unlit':True,'texture':{'width':2,'height':1,'rgb_hex':'00ff0000ff00'}}], 'faces':[0]*12};doc['palette']['faces'][8]=1
  mesh.write_text(json.dumps(doc));lib.avs_next_gpu_release();_,pixels=render(req,960*540*4,True)
  assert pixels[(220*960+530)*4:(220*960+530)*4+4]==bytes([0,255,0,255]);assert pixels[(320*960+430)*4:(320*960+430)*4+4]==bytes([255,0,0,255])
  del doc['texture'] # still requires UV because the slot has a map
  del doc['uv'];mesh.write_text(json.dumps(doc));lib.avs_next_gpu_release();render(req,960*540*4,False)
  print('[PASS] actual GPU embedded texture, UV orientation, perspective and invalid UV rejection')
  # Non-normal modes on opaque and partially transparent layers; last-pass flatten outside coverage.
  from blend_reference import composite, MODES
  a=pathlib.Path(tmp)/'blend-back.png';b=pathlib.Path(tmp)/'blend-front.png'
  png(a,[96,160,224,128]);png(b,[192,80,32,192])
  for mode in MODES:
   blend={'width':4,'height':4,'layers':[{'path':str(a),'transform':t},{'path':str(b),'transform':{**t,'blend':mode,'opacity':.5}}]}
   _,pixels=render(blend,64,True)
   expected=composite([96,160,224,128],[192,80,32,192],mode,.5)
   assert all(abs(pixels[i]-expected[i%4])<=2 for i in range(64)),(mode,pixels[:4],expected)
   _,pixels=render({'width':4,'height':4,'layers':[{'path':str(b),'transform':{**t,'blend':mode,'scale':.5}}]},64,True)
   assert pixels[:4]==bytes([0,0,0,255]);assert all(abs(pixels[20+i]-v)<=1 for i,v in enumerate((145,60,24,255)))
  lib.avs_next_gpu_release()
  print('[PASS] actual GPU six blend modes, partial alpha and transparent background')
  print('[PASS] actual AVSV cubic stroke and GPU composition')
  print('[PASS] actual AVSV rasterization and GPU composition')
  print('[PASS] actual AVI frame seek and GPU cache reuse')
  print('[PASS] actual GPU raster stack, cache reuse/invalidation, canvas reuse, release/reinit:',r['adapter'])
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--core',type=pathlib.Path,default=ROOT/'Core');p.add_argument('--hardware',action='store_true');a=p.parse_args()
 name={'Windows':'avs_ffi.dll','Linux':'libavs_ffi.so','Darwin':'libavs_ffi.dylib'}[platform.system()]
 lib=C.CDLL(str(a.core/'target/release'/name));check(lib,a.hardware)
 from sequence_smoke import check as check_sequence
 check_sequence(lib,a.hardware)
 if not a.hardware:print('[NOT RUN] GPU hardware dispatch (use --hardware)')
