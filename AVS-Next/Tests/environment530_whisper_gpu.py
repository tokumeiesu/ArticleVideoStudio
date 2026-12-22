"""Host compiled GPU proof/FFI fixture; no actual GPU, upstream build or model."""
import ctypes as C, os, pathlib, runpy, subprocess, tempfile, unittest, json, zipfile
import environment272_android_whisper as old
ROOT=old.ROOT; CORE=ROOT/'Core/native_whisper'
HEADER=old.HEADER.replace('struct whisper_context {int mode;};struct whisper_state{};', '''#include <vector>
struct whisper_state;struct whisper_context {int mode;whisper_state* state;};''').replace('bool use_gpu=true;','bool use_gpu=true;int gpu_device=0;')
FAKE=r'''
#include <string>
struct Dev {int type;const char* name;};using ggml_backend_dev_t=Dev*;using ggml_backend_t=Dev*;
enum {GGML_BACKEND_DEVICE_TYPE_GPU=1,GGML_OP_MUL_MAT=1};
struct ggml_tensor {int op;Dev* dev;};
struct Sched {bool(*cb)(ggml_tensor*,bool,void*)=nullptr;void* u=nullptr;};using ggml_backend_sched_t=Sched*;
static Dev cpu{0,"CPU"},other{1,"Other"},gpu{1,"Vulkan"};static bool missing=false;
size_t ggml_backend_dev_count(){return missing?2:3;}Dev* ggml_backend_dev_get(size_t i){return i==0?&cpu:i==1?&other:&gpu;}
int ggml_backend_dev_type(Dev* d){return d->type;}Dev* ggml_backend_dev_backend_reg(Dev* d){return d;}const char* ggml_backend_reg_name(Dev* d){return d->name;}Dev* ggml_backend_get_device(Dev* d){return d;}
Dev* ggml_backend_sched_get_tensor_backend(Sched*,ggml_tensor* t){return t->dev;}
void ggml_backend_sched_set_eval_callback(Sched* s,bool(*cb)(ggml_tensor*,bool,void*),void* u){s->cb=cb;s->u=u;}
struct whisper_state {Sched s;struct {Sched* sched;} sched_encode{&s};std::vector<Dev*> backends;};
static int seen_ordinal=-1,live=0;extern "C" int fixture_live(){return live;}extern "C" int fixture_ordinal(){return seen_ordinal;}extern "C" void fixture_missing(int v){missing=v;}
whisper_context_params whisper_context_default_params(){return {};}
whisper_context* whisper_init_from_file_with_params(const char* p,whisper_context_params c){
 if(!c.use_gpu||strstr(p,"fail"))return nullptr;seen_ordinal=c.gpu_device;auto* s=new whisper_state;
 int mode=strstr(p,"wrong")?1:strstr(p,"cpuop")?2:strstr(p,"incomplete")?3:strstr(p,"error")?4:0;
 s->backends={mode==1?&other:&gpu,&cpu};++live;return new whisper_context{mode,s};}
void whisper_free(whisper_context* c){delete c->state;delete c;--live;}
whisper_full_params whisper_full_default_params(int){return {};}
int whisper_full(whisper_context* c,whisper_full_params p,const float*,int){
 if(p.abort_callback(p.abort_callback_user_data))return -1;
 auto& s=c->state->s;ggml_tensor t{GGML_OP_MUL_MAT,c->mode==2?&cpu:&gpu};
 if(s.cb&&s.cb(&t,true,s.u)&&c->mode!=3)s.cb(&t,false,s.u);
 return c->mode==4?-1:0;
}
int whisper_full_n_segments(whisper_context*){return 1;}
const char* whisper_full_get_segment_text(whisper_context*,int){return "GPU fixture";}
int64_t whisper_full_get_segment_t0(whisper_context*,int){return 0;}
int64_t whisper_full_get_segment_t1(whisper_context*,int){return 50;}
extern "C" int avs_whisper_e10d_abi(){return 1;}
extern "C" int avs_whisper_e10d_transcribe(const char*,const float*,int,const char*,int,int(*)(void*),void(*)(int,void*),int(*)(int64_t,int64_t,const char*,int,void*),void*){return -99;}
'''
class GPU(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();w=pathlib.Path(cls.tmp.name);cls.work=w
  (w/'whisper.h').write_text(HEADER);(w/'fixture.cpp').write_text('#include "whisper.h"\n#include <cstring>\n'+FAKE+'\n#include "AvsWhisperProof530.inc"\n')
  lib=w/'lib.so';subprocess.run(['g++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_WHISPER_GPU530="vulkan"','-I'+str(w),'-I'+str(CORE),str(w/'fixture.cpp'),str(CORE/'AvsWhisperJob272.cpp'),str(CORE/'AvsWhisperGpu530.cpp'),'-o',str(lib)],check=True)
  cls.lib=C.CDLL(str(lib));cls.fn=cls.lib.avs_whisper_gpu530;cls.fn.argtypes=[C.c_char_p]*4;assert cls.lib.avs_whisper_gpu530_abi()==530
 @classmethod
 def tearDownClass(cls):cls.tmp.cleanup()
 def setUp(self):
  self.t=tempfile.TemporaryDirectory(dir=self.work);self.addCleanup(self.t.cleanup);self.job=pathlib.Path(self.t.name);self.wav=self.job/'audio.wav';self.out=self.job/'out.json';self.marker=self.job/'cancel';self.lib.fixture_missing(0)
  import wave
  with wave.open(str(self.wav),'wb') as w:w.setparams((1,2,16000,0,'NONE','not compressed'));w.writeframes(bytes(32000))
 def run_job(self,model='model'):
  rc=self.fn(*map(os.fsencode,(model,self.wav,self.out,self.marker)));self.assertEqual(self.lib.fixture_live(),0);return rc
 def test_gpu_completed(self):
  self.assertEqual(self.run_job(),0);self.assertEqual(self.lib.fixture_ordinal(),1);self.assertEqual(json.loads(self.out.read_text())['segments'][0]['text'],'GPU fixture');self.assertEqual(self.run_job(),-12)
 def test_device_missing(self):
  self.lib.fixture_missing(1);self.assertEqual(self.run_job(),-29);self.assertFalse(self.out.exists())
 def test_wrong_device(self):
  self.assertEqual(self.run_job('wrong'),-29);self.assertFalse(self.out.exists())
 def test_no_gpu_completion(self):
  for model in ('cpuop','incomplete'):
   self.assertEqual(self.run_job(model),-30);self.assertFalse(self.out.exists())
 def test_fail_cancel_and_reuse(self):
  self.assertEqual(self.run_job('error'),-3);self.assertEqual(self.run_job('fail'),-2);self.marker.touch();self.assertEqual(self.run_job(),1);self.assertFalse(self.out.exists());self.marker.unlink();self.assertEqual(self.run_job(),0)
 def test_apk_gpu_receipt(self):
  b=runpy.run_path(str(ROOT/'Adapters/Android/whisper_build272.py'));f=self.job/'app.apk';data=b'\x7fELF\x02\x01'+bytes(10)+b'\x03\x00\xb7\x00';profile={'status':'bundled'}
  def stage(record):
   with zipfile.ZipFile(f,'w') as z:z.writestr('assets/avs-diffusion291-vulkan.json',json.dumps(profile));z.writestr('assets/'+b['GPU_RECEIPT'],json.dumps(record));z.writestr('lib/arm64-v8a/'+b['GPU_LIB'],data)
  stage(b['_gpu_record'](data))
  with zipfile.ZipFile(f) as z:b['verify_gpu'](z)
  stage(b['_gpu_record'](data+b'bad'))
  with zipfile.ZipFile(f) as z:self.assertRaises(RuntimeError,b['verify_gpu'],z)
if __name__=='__main__':unittest.main(verbosity=2)
