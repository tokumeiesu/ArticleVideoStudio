"""Real bridge compiled against deterministic fake GPU tensors. No GPU claims."""
import ctypes as C, pathlib, runpy, subprocess, tempfile, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSETS=ROOT/'Flutter/assets/environment/diffusion'
HEADER=runpy.run_path(str(ROOT/'Tests/environment265_reference.py'))['HEADER']
GGML='''#pragma once
#include <cstddef>
#include <cstring>
struct Device { const char* name; int type; };
using ggml_backend_dev_t=Device*;
constexpr int GGML_BACKEND_DEVICE_TYPE_GPU=1,GGML_BACKEND_DEVICE_TYPE_IGPU=2,GGML_OP_MUL_MAT=1;
struct ggml_tensor {int op;Device* buffer;ggml_tensor* view_src;};
inline Device* ggml_backend_buffer_get_type(Device* d){return d;}
inline Device* ggml_backend_buft_get_device(Device* d){return d;}
inline const char* ggml_backend_dev_name(Device* d){return d->name;}
inline int ggml_backend_dev_type(Device* d){return d->type;}
inline Device* ggml_backend_dev_get(size_t i){static Device rows[]={{"Vulkan0",1},{"Vulkan1",1},{"Metal0",2},{"Metal1",2},{"Vulkan99",1},{"cpu",0}};return i<6?&rows[i]:nullptr;}
inline size_t ggml_backend_dev_count(){return 6;}
inline void ggml_backend_dev_memory(Device* d,size_t* free,size_t* total){*total=std::strcmp(d->name,"Metal1")?size_t(8)*1024*1024*1024:0;*free=*total/2;}
'''
HEADER=HEADER.replace('struct sd_ctx_t {std::atomic<bool> cancelled{false};};','''#include "ggml.h"
struct sd_ctx_t {std::atomic<bool> cancelled{false};const char* backend=nullptr;};
using Eval=bool(*)(ggml_tensor*,bool,void*);
static Eval eval=nullptr;static void* eval_data=nullptr;
inline void sd_set_backend_eval_callback(Eval e,void* d){eval=e;eval_data=d;}
''').replace('return p->model_path&&*p->model_path?new sd_ctx_t():nullptr;', 'auto c=p->model_path&&*p->model_path?new sd_ctx_t():nullptr;if(c)c->backend=p->backend;return c;').replace('Vulkan0\\tfixture\\nMetal0\\tfixture\\n','Vulkan0\\tfixture\\nMetal0\\tfixture\\nCUDA0\\tfixture\\n').replace('if(std::strcmp(p->prompt,"landscape")', '''if(eval){
 Device gpu{c->backend,1},cpu{"cpu",0},other{"Vulkan99",1};
 ggml_tensor t{GGML_OP_MUL_MAT,&gpu,nullptr},wrong=t;
 if(!std::strcmp(p->prompt,"cpu-buffer"))t.buffer=&cpu;
 if(!std::strcmp(p->prompt,"wrong-device"))t.buffer=&other;
 if(!std::strcmp(p->prompt,"wrong-op"))t.op=0;
 if(std::strcmp(p->prompt,"no-callback")&&eval(&t,true,eval_data)&&std::strcmp(p->prompt,"no-completion"))eval(!std::strcmp(p->prompt,"wrong-tensor")?&wrong:&t,false,eval_data);
 }
 if(std::strcmp(p->prompt,"landscape")''')
class GpuCompletion(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.root=pathlib.Path(cls.tmp.name)
  (cls.root/'ggml.h').write_text(GGML);(cls.root/'ggml-backend.h').write_text('#include "ggml.h"\n');(cls.root/'stable-diffusion.h').write_text(HEADER)
  lib=cls.root/'proof.so';subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_DIFFUSION_GPU537=1','-DAVS_DIFFUSION_CUDA302=1','-I'+str(cls.root),str(ASSETS/'AvsDiffusionE11.cpp'),str(ASSETS/'AvsMediaE11.cpp'),'-lz','-o',str(lib)],check=True,timeout=60)
  cls.native=C.CDLL(str(lib));cls.native_run=cls.native.avs_diffusion_e11_run
  cls.native_run.argtypes=[C.c_char_p]*6+[C.c_int]*3+[C.c_int64]+[C.c_int]*3+[C.c_char_p]*2+[C.c_void_p,C.c_char_p,C.c_int];cls.native_run.restype=C.c_int
 @classmethod
 def tearDownClass(cls):cls.tmp.cleanup()
 def generate(self,backend,prompt):
  out=self.root/'image.png';out.unlink(missing_ok=True);err=C.create_string_buffer(4096)
  self.native.avs_diffusion_e11_reset();rc=self.native_run(b'model',b'',b'',b'',prompt.encode(),b'',256,256,1,42,1,1,2,backend.encode(),str(out).encode(),None,err,len(err));return rc,out,err.value
 def test_all_gpu_devices(self):
  for backend in ('CUDA0','Vulkan0','Metal0'):
   with self.subTest(backend=backend):
    rc,out,_=self.generate(backend,'sample');self.assertEqual(rc,1);self.assertEqual(out.read_bytes()[:8],b'\x89PNG\r\n\x1a\n')
 def test_reject_missing_or_mismatched_completion(self):
  for prompt in ('cpu-buffer','wrong-device','wrong-op','no-callback','no-completion','wrong-tensor'):
   with self.subTest(prompt=prompt):
    rc,out,err=self.generate('Vulkan0',prompt);self.assertEqual(rc,-1);self.assertFalse(out.exists());self.assertIn(b'completion not observed',err)
 def test_cpu_unchanged_and_no_stale_evidence(self):
  self.assertEqual(self.generate('Metal0','sample')[0],1)
  self.assertEqual(self.generate('Metal0','no-callback')[0],-1)
  self.assertEqual(self.generate('cpu','no-callback')[0],1)
 def test_build_routes(self):
  for file in ('Flutter/assets/environment/diffusion/CMakeLists.txt','Adapters/Android/Diffusion291.cmake.txt','Adapters/iOS/Diffusion290.cmake.txt'):
   self.assertIn('AVS_DIFFUSION_GPU537=1',(ROOT/file).read_text())
  self.assertIn('diffusion/AvsGpuProof537.h',(ROOT/'Flutter/lib/environment_diffusion.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
