"""Actual ported C++ bridge and file adapter, fixture llama API (not actual model)."""
import ctypes as C, tempfile, pathlib, subprocess, unittest, sys, json, plistlib, zipfile, importlib.util, threading, time
ROOT=pathlib.Path(__file__).resolve().parents[1]
HEADER=r'''
#pragma once
#include <cstdint>
#include <cstring>
#include <string>
#include <algorithm>
#include <atomic>
#include <thread>
#include <chrono>
using llama_token=int32_t;
struct llama_model{};struct llama_vocab{};struct llama_context{int n=0;bool(*abort)(void*);void* data;};struct llama_sampler{};
struct llama_chat_message{const char* role;const char* content;};
struct llama_model_params{int n_gpu_layers;bool(*progress_callback)(float,void*);void* progress_callback_user_data;};
struct llama_context_params{int n_ctx,n_batch,n_ubatch,n_threads,n_threads_batch;bool(*abort_callback)(void*);void* abort_callback_data;};
struct llama_batch{int n;};
inline std::atomic<int> avs_fixture274_live{0}, avs_fixture274_slow{0}, avs_fixture274_truncate{0}, avs_fixture274_templates{0};
extern "C" __attribute__((visibility("default"))) inline int fixture_live(){return avs_fixture274_live;}
extern "C" __attribute__((visibility("default"))) inline void fixture_slow(int v){avs_fixture274_slow=v;}
extern "C" __attribute__((visibility("default"))) inline void fixture_truncate(int v){avs_fixture274_truncate=v;}
extern "C" __attribute__((visibility("default"))) inline int fixture_templates(){return avs_fixture274_templates;}
inline void llama_backend_init(){++avs_fixture274_live;}inline void llama_backend_free(){--avs_fixture274_live;}
inline llama_model_params llama_model_default_params(){return {};}
inline llama_model* llama_model_load_from_file(const char*,llama_model_params p){if(p.n_gpu_layers!=0||!p.progress_callback(0,p.progress_callback_user_data))return nullptr;++avs_fixture274_live;return new llama_model;}
inline void llama_model_free(llama_model* m){delete m;--avs_fixture274_live;}
inline bool llama_model_has_encoder(llama_model*){return false;}
inline const char* llama_model_chat_template(llama_model*,const char*){return "fixture";}
inline int llama_chat_apply_template(const char*,llama_chat_message* m,int n,bool add,char* buf,int size){if(n!=2||strcmp(m[0].role,"system")||strcmp(m[1].role,"user")||!add||strcmp(m[0].content,"system instruction"))return -1;++avs_fixture274_templates;std::string p=m[1].content;if(p.size()>=size)return -1;memcpy(buf,p.data(),p.size());return int(p.size());}
inline const llama_vocab* llama_model_get_vocab(llama_model*){static llama_vocab v;return &v;}
inline int llama_tokenize(const llama_vocab*,const char*,int n,llama_token* t,int cap,bool,bool){if(n>cap)return -n;std::fill(t,t+n,1);return n;}
inline llama_context_params llama_context_default_params(){return {};}
inline llama_context* llama_init_from_model(llama_model*,llama_context_params p){if(p.n_ctx!=4096||p.n_threads!=4)return nullptr;++avs_fixture274_live;return new llama_context{0,p.abort_callback,p.abort_callback_data};}
inline void llama_free(llama_context* c){delete c;--avs_fixture274_live;}
inline llama_sampler* llama_sampler_init_greedy(){++avs_fixture274_live;return new llama_sampler;}
inline void llama_sampler_free(llama_sampler* s){delete s;--avs_fixture274_live;}
inline llama_batch llama_batch_get_one(llama_token*,int n){return {n};}
inline int llama_decode(llama_context* c,llama_batch b){if(avs_fixture274_slow)std::this_thread::sleep_for(std::chrono::milliseconds(150));return c->abort(c->data)?1:0;}
inline llama_token llama_sampler_sample(llama_sampler*,llama_context* c,int){return avs_fixture274_truncate?1:++c->n;}
inline bool llama_vocab_is_eog(const llama_vocab*,llama_token t){return t>=3;}
inline int llama_token_to_piece(const llama_vocab*,llama_token t,char* p,int n,int,bool){const char* s=t==1?"\xe3\x81":"\x82";int k=t==1?2:1;memcpy(p,s,k);return k;}
'''
# Force export fixture counters from a TU; header is also used in old bridge.
EXTRA='''#include "llama.h"\nextern "C" int test_live(){return fixture_live();} extern "C" void test_slow(int n){fixture_slow(n);} extern "C" void test_truncate(int n){fixture_truncate(n);} extern "C" int test_templates(){return fixture_templates();}\n'''
class Native(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.t=tempfile.TemporaryDirectory();cls.w=pathlib.Path(cls.t.name);(cls.w/'llama.h').write_text(HEADER);(cls.w/'fixture.cpp').write_text(EXTRA)
  subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-I'+str(cls.w),str(ROOT/'Core/native_llama/AvsAiE10.cpp'),str(ROOT/'Core/native_llama/AvsLlamaJob274.cpp'),str(cls.w/'fixture.cpp'),'-o',str(cls.w/'lib.so')],check=True)
  cls.lib=C.CDLL(str(cls.w/'lib.so'));cls.run_native=cls.lib.avs_llama_job274;cls.run_native.argtypes=[C.c_char_p]*5+[C.c_int];cls.run_native.restype=C.c_int
 @classmethod
 def tearDownClass(cls):cls.t.cleanup()
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory(dir=self.w);self.d=pathlib.Path(self.tmp.name);self.model=self.d/'model.gguf';self.model.write_bytes(b'GGUF'+bytes(60));self.out=self.d/'result';self.cancel=self.d/'cancel';self.lib.test_slow(0);self.lib.test_truncate(0)
 def tearDown(self):self.assertEqual(self.lib.test_live(),0);self.tmp.cleanup()
 def invoke(self,prompt=b'hello',limit=32,out=None):return self.run_native(str(self.model).encode(),b'system instruction',prompt,str(out or self.out).encode(),str(self.cancel).encode(),limit)
 def test_generation_utf8_and_release(self):
  self.assertEqual(self.lib.avs_llama_job274_abi(),274);before=self.lib.test_templates();self.assertEqual(self.invoke(),0);self.assertEqual(self.out.read_text(),'あ');self.assertEqual(self.lib.test_templates(),before+1);self.assertEqual(self.lib.test_live(),0);self.assertEqual(self.invoke(),-22);self.out.unlink();self.assertEqual(self.invoke(),0)
 def test_large_sparse_model_reaches_loader(self):
  with self.model.open('r+b') as f:f.truncate(3*1024**3)
  self.assertEqual(self.invoke(),0);self.assertEqual(self.out.read_text(),'あ')
 def test_context_limit(self):self.assertEqual(self.invoke(b'a'*4000,512),-6);self.assertFalse(self.out.exists())
 def test_truncated_output(self):self.lib.test_truncate(1);self.assertEqual(self.invoke(limit=2),1);self.assertTrue(self.out.exists())
 def test_invalid_model_and_limits(self):
  self.assertEqual(self.invoke(limit=513),-20);self.model.write_bytes(b'BAD!'+bytes(60));self.assertEqual(self.invoke(),-23);self.assertFalse(self.out.exists())
 def test_cancel_before(self):self.cancel.touch();self.assertEqual(self.invoke(),-2);self.assertFalse(self.out.exists())
 def test_cancel_during_and_exclusive(self):
  self.lib.test_slow(1);rc=[];t=threading.Thread(target=lambda:rc.append(self.invoke()));t.start();deadline=time.monotonic()+2
  while self.lib.test_live()<4 and time.monotonic()<deadline:time.sleep(.01)
  self.assertEqual(self.lib.test_live(),4);self.assertEqual(self.invoke(out=self.d/'other'),-21);self.cancel.touch();t.join(3);self.assertFalse(t.is_alive());self.assertEqual(rc,[-2]);self.assertFalse(self.out.exists())
 def test_source_identity(self):
  old=ROOT.parent/'Source/Adapters/Android/AvsAiE10.cpp';s=(ROOT/'Core/native_llama/AvsAiE10.cpp').read_text()
  if old.is_file():self.assertIn('llama_sampler_sample(sampler.get(),ctx.get(),-1)',old.read_text());self.assertIn('llama_sampler_sample(sampler.get(),ctx.get(),-1)',s)
  self.assertIn('llama_backend_free',s);self.assertIn('n_gpu_layers=0',s)
class Bundles(unittest.TestCase):
 def test_android(self):
  path=ROOT/'Adapters/Android/llama_build274.py';spec=importlib.util.spec_from_file_location('android_llama',path);b=importlib.util.module_from_spec(spec);spec.loader.exec_module(b)
  self.assertEqual(b.COMMIT,'a7a98e0fffed794396b3fbad4dcdbbc184963645')
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t)/'apk.zip'
   def write(h):
    with zipfile.ZipFile(p,'w') as z:z.writestr('lib/arm64-v8a/'+b.LIB,h);z.writestr('assets/avs-llama-LICENSE.txt','fixture');z.writestr('assets/avs-llama-commit.txt',b.COMMIT)
   h=b'\x7fELF\x02\x01'+bytes(10)+b'\x03\x00\xb7\x00';write(h)
   with zipfile.ZipFile(p) as z:b.verify(z)
   write(h[:-2]+b'\x3e\x00')
   with zipfile.ZipFile(p) as z:self.assertRaises(RuntimeError,b.verify,z)
 def test_ios(self):
  from types import SimpleNamespace
  import environment273_ios_whisper as w
  sys.path.insert(0,str(ROOT/'Adapters/iOS'));import llama_build274 as b
  with tempfile.TemporaryDirectory() as t:
   t=pathlib.Path(t);fw=t/'Llama274/bundle'/b.REL;fw.mkdir(parents=True);(fw/b.NAME).write_bytes(w.thin());(fw/'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable':b.NAME,'CFBundleSupportedPlatforms':['iPhoneOS'],'CFBundlePackageType':'FMWK'}));(fw/'LICENSE.txt').write_text('fixture');(fw/'source.json').write_text(json.dumps({'commit':b.COMMIT,'backend':'cpu+metal','job_abi':274,'gpu_abi':529,'license_sha256':b.sha(fw/'LICENSE.txt')}));app=t/'AVS.app';app.mkdir();b.attach(SimpleNamespace(work=t),app);self.assertEqual(b.verify(app),app/b.REL);(app/b.REL/b.NAME).write_bytes(w.thin(platform=7));self.assertRaises(ValueError,b.verify,app)
if __name__=='__main__':unittest.main(verbosity=2)
