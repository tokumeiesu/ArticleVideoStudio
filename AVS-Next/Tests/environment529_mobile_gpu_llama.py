"""Compile real bridge against a controlled pinned-API fixture, not real GPU/model."""
import ctypes as C, json, pathlib, subprocess, tempfile, threading, time, unittest, zipfile
from environment274_mobile_llama import HEADER, EXTRA, ROOT

# Extend the earlier CPU fixture with device selection and scheduler observation.
GPU_HEADER=HEADER.replace('struct llama_model{};', '''
struct Device{int kind;const char* name;};using ggml_backend_dev_t=Device*;
inline Device cpu{0,"CPU"},metal{2,"Metal"},vulkan{1,"Vulkan"};
inline int gpu_mode=1,observed=1;
constexpr int GGML_BACKEND_DEVICE_TYPE_GPU=1,GGML_BACKEND_DEVICE_TYPE_IGPU=2;
inline bool llama_supports_gpu_offload(){return gpu_mode!=0;}
inline size_t ggml_backend_dev_count(){return 3;}
inline Device* ggml_backend_dev_get(size_t i){return i==0?&cpu:i==1?&metal:&vulkan;}
inline int ggml_backend_dev_type(Device* d){return d->kind;}
inline Device* ggml_backend_dev_backend_reg(Device* d){return d;}
inline const char* ggml_backend_reg_name(Device* d){return gpu_mode==2?"wrong":d->name;}
constexpr int GGML_OP_MUL_MAT=1,GGML_OP_MUL_MAT_ID=2;
struct ggml_tensor{int op;Device* buffer;ggml_tensor* view_src;};
inline Device* ggml_backend_buffer_get_type(Device* d){return d;}
inline Device* ggml_backend_buft_get_device(Device* d){return d;}
inline Device* chosen=nullptr;
struct llama_model{};''').replace('void* data;};struct llama_sampler', 'void* data;bool(*eval)(ggml_tensor*,bool,void*);void* eval_data;};struct llama_sampler').replace('struct llama_model_params{int n_gpu_layers;', 'struct llama_model_params{ggml_backend_dev_t* devices;int n_gpu_layers;').replace('struct llama_context_params{int n_ctx', 'struct llama_context_params{bool(*cb_eval)(ggml_tensor*,bool,void*);void* cb_eval_user_data;bool offload_kqv,op_offload;int n_ctx').replace('if(p.n_gpu_layers!=0||!p.progress_callback(0,p.progress_callback_user_data))return nullptr;', '''if(!p.progress_callback(0,p.progress_callback_user_data))return nullptr;chosen=nullptr;
if(p.n_gpu_layers!=0){if(p.n_gpu_layers!=999||!p.devices||!p.devices[0]||p.devices[1])return nullptr;chosen=p.devices[0];}''').replace('new llama_context{0,p.abort_callback,p.abort_callback_data}', 'new llama_context{0,p.abort_callback,p.abort_callback_data,p.cb_eval,p.cb_eval_user_data}').replace('return c->abort(c->data)?1:0;', '''if(c->abort(c->data))return 1;
if(c->eval){ggml_tensor t{GGML_OP_MUL_MAT,observed?chosen:&cpu,nullptr},other=t;
if(c->eval(&t,true,c->eval_data)&&observed!=2&&!(observed==4&&c->n>0))c->eval(observed==3?&other:&t,false,c->eval_data);}return 0;''')
GPU_EXTRA=EXTRA+'''\nextern "C" void mode529(int n,int o){gpu_mode=n;observed=o;} extern "C" int device529(){return chosen?chosen->kind:0;}\n'''
class NativeGpu(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.root=pathlib.Path(cls.tmp.name);(cls.root/'llama.h').write_text(GPU_HEADER);(cls.root/'fixture.cpp').write_text(GPU_EXTRA)
  cls.libs={}
  for backend in ('metal','vulkan'):
   path=cls.root/(backend+'.so');subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_LLAMA_GPU529="'+backend+'"','-I'+str(cls.root),str(ROOT/'Core/native_llama/AvsAiE10.cpp'),str(ROOT/'Core/native_llama/AvsLlamaJob274.cpp'),str(cls.root/'fixture.cpp'),'-o',str(path)],check=True)
   lib=C.CDLL(str(path));
   for fn in (lib.avs_llama_job274,lib.avs_llama_gpu529):fn.argtypes=[C.c_char_p]*5+[C.c_int];fn.restype=C.c_int
   cls.libs[backend]=lib
 @classmethod
 def tearDownClass(cls):cls.tmp.cleanup()
 def setUp(self):
  self.t=tempfile.TemporaryDirectory(dir=self.root);self.d=pathlib.Path(self.t.name);self.model=self.d/'m.gguf';self.model.write_bytes(b'GGUF'+bytes(60));self.out=self.d/'output';self.cancel=self.d/'cancel'
  for l in self.libs.values():l.mode529(1,1);l.test_slow(0);l.test_truncate(0)
 def tearDown(self):
  for l in self.libs.values():self.assertEqual(l.test_live(),0)
  self.t.cleanup()
 def run_job(self,l,gpu=True):
  return (l.avs_llama_gpu529 if gpu else l.avs_llama_job274)(str(self.model).encode(),b'system instruction',b'hello',str(self.out).encode(),str(self.cancel).encode(),32)
 def test_metal_and_vulkan_select_exact_device(self):
  for key,expected in [('metal',2),('vulkan',1)]:
   l=self.libs[key];self.assertEqual(l.avs_llama_gpu529_abi(),529);self.assertEqual(self.run_job(l),0);self.assertEqual(l.device529(),expected);self.assertEqual(self.out.read_text(),'あ');self.out.unlink();self.assertEqual(self.run_job(l,False),0);self.assertEqual(l.device529(),0);self.out.unlink()
 def test_wrong_registry_or_no_gpu_rejected(self):
  l=self.libs['metal']
  for mode in (0,2):l.mode529(mode,1);self.assertEqual(self.run_job(l),-29);self.assertFalse(self.out.exists())
 def test_unobserved_compute_rejected(self):
  l=self.libs['vulkan']
  for observed in (0,2,3,4):l.mode529(1,observed);self.assertEqual(self.run_job(l),-30);self.assertFalse(self.out.exists())
 def test_cancel_and_release(self):
  l=self.libs['vulkan'];l.test_slow(1);result=[];t=threading.Thread(target=lambda:result.append(self.run_job(l)));t.start();end=time.monotonic()+2
  while l.test_live()<4 and time.monotonic()<end:time.sleep(.01)
  self.assertEqual(l.test_live(),4);self.cancel.touch();t.join(3);self.assertFalse(t.is_alive());self.assertEqual(result,[-2]);self.assertFalse(self.out.exists())
class Package(unittest.TestCase):
 def test_android_receipt(self):
  import runpy
  b=runpy.run_path(str(ROOT/'Adapters/Android/llama_build274.py'));data=b'\x7fELF\x02\x01'+bytes(10)+b'\x03\x00\xb7\x00';rec=b['_gpu_record'](data)
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t)/'apk.zip'
   def make(profile,record,payload=None):
    with zipfile.ZipFile(p,'w') as z:
     z.writestr('assets/avs-diffusion291-vulkan.json',json.dumps(profile));z.writestr('assets/'+b['GPU_RECEIPT'],json.dumps(record));
     if payload is not None:z.writestr('lib/arm64-v8a/'+b['GPU_LIB'],payload)
   make({'status':'bundled'},rec,data)
   with zipfile.ZipFile(p) as z:b['verify_gpu'](z)
   make({'status':'bundled'},rec,data+b'bad')
   with zipfile.ZipFile(p) as z:self.assertRaises(RuntimeError,b['verify_gpu'],z)
   skip={'status':'not-bundled','reason':'missing-prerequisites'};make(skip,skip)
   with zipfile.ZipFile(p) as z:b['verify_gpu'](z)
   make(skip,skip,data)
   with zipfile.ZipFile(p) as z:self.assertRaises(RuntimeError,b['verify_gpu'],z)
 def test_source_routes(self):
  s=(ROOT/'Flutter/lib/bundled_llama.dart').read_text();self.assertIn('requestedGpu??await _gpuSelected',s);self.assertIn('gpu:gpu',s);self.assertIn("'backend':gpu?bundledLlamaGpu529Name:'cpu'",s);self.assertIn('runExclusiveSetup',s)
  self.assertIn('llama.mobile.accelerator',(ROOT/'Flutter/lib/environment_setup.dart').read_text())
class DiffusionCleanup(unittest.TestCase):
 def test_invalid_and_cancelled_outputs_removed(self):
  import runpy,os
  from unittest.mock import patch,Mock
  d=runpy.run_path(str(ROOT/'Flutter/assets/environment/diffusion_job.py'));g=d['generate'].__globals__
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t);model=p/'model';model.write_bytes(b'fixture');out=p/'out.png'
   req=dict(prompt='test',negative='',width=256,height=256,steps=2,seed=1)
   for mode in ('native_failure','invalid_png','cancelled'):
    stop=threading.Event();n=Mock()
    def run(*a):
     pathlib.Path(os.fsdecode(a[14])).write_bytes(b'partial')
     if mode=='cancelled':stop.set()
     return 0 if mode=='native_failure' else 1
    n.avs_diffusion_e11_run.side_effect=run
    with patch.dict(g,dict(memory_guard=Mock(),load=lambda *a:n,select_backend=lambda *a:b'cpu',png_check=Mock(side_effect=ValueError('invalid PNG')))):
     with self.assertRaises((ValueError,RuntimeError)):d['generate'](p/'lib',model,req,out,stop)
    self.assertFalse(out.exists(),mode)
if __name__=='__main__':unittest.main(verbosity=2)
