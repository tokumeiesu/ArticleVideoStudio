"""Real FFI contract / optional native GPU comparison, run after building avs_ffi."""
import argparse,ctypes as C,json,platform,tempfile
from pathlib import Path
from gpu_smoke import png
ROOT=Path(__file__).resolve().parents[1]
def check(lib,hardware=False):
 funcs=[lib.avs_next_gpu_frame,lib.avs_next_gpu_frame_private]
 for f in funcs:f.argtypes=[C.c_char_p,C.POINTER(C.c_uint8),C.c_uint32];f.restype=C.c_void_p
 lib.avs_next_free.argtypes=[C.c_void_p];lib.avs_next_free.restype=None
 lib.avs_next_gpu_release.argtypes=[];lib.avs_next_gpu_release.restype=None
 def render(f,req,n,ok):
  out=(C.c_uint8*n)();C.memset(out,17,n);ptr=f(json.dumps(req).encode(),out,n);assert ptr
  try:r=json.loads(C.string_at(ptr))
  finally:lib.avs_next_free(ptr)
  assert r['ok']==ok,r
  return r,bytes(out)
 for f in funcs:
  _,out=render(f,{'width':4,'height':4,'layers':[]},64,False);assert out==bytes([17])*64
 if not hardware:print('[PASS] FFI rejection only; GPU not run');return
 try:
  with tempfile.TemporaryDirectory() as tmp:
   path=Path(tmp)/'test.png';png(path,[43,109,200,255]);t={'x':0,'y':0,'scale':1,'rotation':0,'opacity':1}
   req={'width':768,'height':432,'layers':[{'path':str(path),'transform':t}]}
   a,p=render(funcs[0],req,768*432*4,True);b,q=render(funcs[1],req,768*432*4,True);assert p==q and not a['private_readback'] and b['private_readback'];assert b['canvas_allocations']==a['canvas_allocations']
   for w,h in [(576,324),(384,216),(768,432),(576,324),(384,216)]:
    c,p=render(funcs[1],{**req,'width':w,'height':h},w*h*4,True);center=((h//2)*w+w//2)*4;assert p[center:center+4]==bytes([43,109,200,255]) and p[:4]==bytes([0,0,0,255]);assert c['idle_canvas_bytes']<=16*1024*1024
   assert c['canvas_allocations']==a['canvas_allocations']+2 and c['canvas_reuses']==3
   # Legacy output is untouched when a later layer fails, private output must never be published on failure.
   bad={**req,'layers':req['layers']+[{'path':str(Path(tmp)/'missing.png'),'transform':t}]}
   _,p=render(funcs[0],bad,768*432*4,False);assert p==bytes([17])*(768*432*4)
   render(funcs[1],bad,768*432*4,False)
   _,p=render(funcs[1],req,768*432*4,True);assert p==q
 finally:lib.avs_next_gpu_release()
 print('[PASS] actual native GPU private/legacy RGBA equality, tier reuse, failure recovery')
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--core',type=Path,default=ROOT/'Core');p.add_argument('--hardware',action='store_true');a=p.parse_args();name={'Windows':'avs_ffi.dll','Linux':'libavs_ffi.so','Darwin':'libavs_ffi.dylib'}[platform.system()];check(C.CDLL(str(a.core/'target/release'/name)),a.hardware)
