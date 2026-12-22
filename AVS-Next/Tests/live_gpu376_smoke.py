"""Native GPU hardware smoke, requires compiled avs_ffi and GPU adapter."""
import argparse, ctypes as C, json, platform, time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def check(lib):
 def fn(name,args,restype):
  f=getattr(lib,name);f.argtypes=args;f.restype=restype;return f
 op=fn('avs_next_capture_open',[C.c_char_p],C.c_uint64);push=fn('avs_next_capture_push',[C.c_char_p,C.c_uint64,C.c_uint64,C.POINTER(C.c_uint8),C.c_uint32],C.c_int32);close=fn('avs_next_capture_close',[C.c_char_p,C.c_uint64],None)
 render=fn('avs_next_gpu_frame_private',[C.c_char_p,C.POINTER(C.c_uint8),C.c_uint32],C.c_void_p);free=fn('avs_next_free',[C.c_void_p],None);release=fn('avs_next_gpu_release',[],None)
 id=b'1234567890abcdef1234567890abcdef';token=0;n=768*432*4;out=(C.c_uint8*n)()
 layer={'path':'avs-live://'+id.decode(),'transform':{'x':0,'y':0,'scale':1,'rotation':0,'opacity':1}};request=json.dumps({'width':768,'height':432,'layers':[layer,layer]}).encode()
 def draw(color):
  ptr=render(request,out,n);assert ptr
  try:info=json.loads(C.string_at(ptr))
  finally:free(ptr)
  assert info['ok'],info;assert bytes(out)==bytes(color)*(768*432);return info
 def send(color,pts):
  src=(C.c_uint8*n).from_buffer_copy(bytes(color)*(768*432));assert push(id,token,pts,src,n)==0
 try:
  release();token=op(id);assert token;send((11,55,99,255),0);a=draw((11,55,99,255));b=draw((11,55,99,255));assert (a['live_gpu_allocations'],a['live_gpu_uploads'])==(1,1);assert (b['live_gpu_allocations'],b['live_gpu_uploads'],b['live_gpu_reuses'])==(1,1,1)
  send((88,44,22,255),1);c=draw((88,44,22,255));assert c['live_gpu_uploads']==2 and c['live_gpu_allocations']==1
  close(id,token);token=op(id);assert token;send((33,66,99,255),1);d=draw((33,66,99,255));assert d['live_gpu_uploads']==3 # token changes even with equal PTS
  time.sleep(2.1);e=draw((0,0,0,255));assert e['live_gpu_bytes']==4
  close(id,token);token=0;draw((0,0,0,255))
 finally:
  if token:close(id,token)
  release()
 print('[PASS] real GPU duplicate source, repeat, new frame, same PTS reopen, stale blank')
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--core',type=Path,default=ROOT/'Core');a=p.parse_args();name={'Windows':'avs_ffi.dll','Linux':'libavs_ffi.so','Darwin':'libavs_ffi.dylib'}[platform.system()];check(C.CDLL(str(a.core/'target/release'/name)))
