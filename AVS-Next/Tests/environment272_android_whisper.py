"""Compile the unchanged old Android E10d bridge plus actual Next file-job ABI.
Fixture whisper API: not an NDK build, official model inference, or Dart test.
"""
import ctypes as C, hashlib,json,os, pathlib,runpy,subprocess,sys,tempfile,threading,time,unittest,wave,zipfile
from concurrent.futures import ThreadPoolExecutor
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Adapters/Android';LEG=ROOT.parent/'Source/Adapters/Android'
HEADER=r'''
#pragma once
#include <cstdint>
struct whisper_context {int mode;};struct whisper_state{};
struct whisper_context_params{bool use_gpu=true;};
struct whisper_full_params{int strategy;float temperature,temperature_inc;struct {int best_of;} greedy;struct {int beam_size;} beam_search;int n_threads;const char* language;bool translate,print_progress,print_realtime,print_timestamps,print_special;bool(*abort_callback)(void*);void* abort_callback_user_data;void(*progress_callback)(whisper_context*,whisper_state*,int,void*);void* progress_callback_user_data;};
enum{WHISPER_SAMPLING_GREEDY,WHISPER_SAMPLING_BEAM_SEARCH};
whisper_context_params whisper_context_default_params();whisper_context* whisper_init_from_file_with_params(const char*,whisper_context_params);void whisper_free(whisper_context*);int whisper_is_multilingual(whisper_context*);
whisper_full_params whisper_full_default_params(int);int whisper_full(whisper_context*,whisper_full_params,const float*,int);int whisper_full_n_segments(whisper_context*);const char* whisper_full_get_segment_text(whisper_context*,int);int64_t whisper_full_get_segment_t0(whisper_context*,int);int64_t whisper_full_get_segment_t1(whisper_context*,int);
'''
FIXTURE=r'''
#include "whisper.h"
#include <atomic>
#include <thread>
#include <chrono>
#include <cstring>
#include <cmath>
static std::atomic<int> live{0},loaded{0};
extern "C" int fixture_live(){return live;}extern "C" int fixture_loaded(){return loaded;}
whisper_context_params whisper_context_default_params(){return {};}
whisper_context* whisper_init_from_file_with_params(const char* p,whisper_context_params c){if(c.use_gpu||strstr(p,"fail"))return nullptr;live++;loaded++;return new whisper_context{strstr(p,"slow")?1:strstr(p,"bad")?2:strstr(p,"silent")?3:0};}
void whisper_free(whisper_context* c){delete c;live--;}
int whisper_is_multilingual(whisper_context*){return 1;}
whisper_full_params whisper_full_default_params(int){return {};}
int whisper_full(whisper_context* c,whisper_full_params p,const float* x,int n){if(p.strategy!=WHISPER_SAMPLING_BEAM_SEARCH||p.greedy.best_of!=5||p.beam_search.beam_size!=5||p.temperature!=0.f||p.temperature_inc!=.2f||p.n_threads!=4||strcmp(p.language,"auto")||n!=16000||fabs(x[0]+1.f)>0.0001f||fabs(x[1]-32767.f/32768.f)>0.0001f)return -1;
 if(c->mode==1){for(int i=0;i<200;i++){if(p.abort_callback(p.abort_callback_user_data))return -1;std::this_thread::sleep_for(std::chrono::milliseconds(10));}}
 p.progress_callback(c,nullptr,100,p.progress_callback_user_data);return 0;}
int whisper_full_n_segments(whisper_context* c){return c->mode==3?0:2;}
const char* whisper_full_get_segment_text(whisper_context*,int i){return i?"2nd \\\"line\\\"":"日本語 --> test";}
int64_t whisper_full_get_segment_t0(whisper_context*,int i){return i?50:0;}
int64_t whisper_full_get_segment_t1(whisper_context* c,int i){return i?(c->mode==2?200:100):50;}
'''
class Tests(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.temp=tempfile.TemporaryDirectory(prefix='avs-whisper272-');cls.work=pathlib.Path(cls.temp.name);w=cls.work
  (w/'whisper.h').write_text(HEADER);(w/'fixture.cpp').write_text(FIXTURE);(w/'android').mkdir();(w/'android/log.h').write_text('#pragma once\n#define ANDROID_LOG_INFO 4\ninline int __android_log_print(int,const char*,const char*,...){return 0;}\n')
  lib=w/'bridge.so';subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-I'+str(w),str(A/'AvsWhisperE10d.cpp'),str(ROOT/'Core/native_whisper/AvsWhisperJob272.cpp'),str(w/'fixture.cpp'),'-o',str(lib)],check=True)
  cls.lib=C.CDLL(str(lib));cls.run_native=cls.lib.avs_whisper_job272;cls.run_native.argtypes=[C.c_char_p]*4;cls.run_native.restype=C.c_int
  assert cls.lib.avs_whisper_job272_abi()==272
 @classmethod
 def tearDownClass(cls):cls.temp.cleanup()
 def setUp(self):
  self.t=tempfile.TemporaryDirectory(dir=self.work,prefix='日本語-');self.addCleanup(self.t.cleanup);self.job=pathlib.Path(self.t.name);self.wav=self.job/'audio.wav';self.out=self.job/'transcript.json';self.cancel=self.job/'cancel'
  with wave.open(str(self.wav),'wb') as w:w.setparams((1,2,16000,0,'NONE','not compressed'));w.writeframes(b'\x00\x80\xff\x7f'+bytes(31996))
 def run_job(self,model='model',out=None):return self.run_native(os.fsencode(self.job/model),os.fsencode(self.wav),os.fsencode(out or self.out),os.fsencode(self.cancel))
 def test_exact_legacy_and_model_pins(self):
  self.assertEqual(runpy.run_path(str(A/'whisper_build272.py'))['COMMIT'],'2eeeba56e9edd762b4b38467bab96c2517163158')
  old=(ROOT/'Flutter/assets/environment/whisper_job.py').read_text();dart=(ROOT/'Flutter/lib/bundled_whisper.dart').read_text();import re
  for key in re.findall(r'[a-f0-9]{64}|80da2d8bfee42b0e836fc3a9890373e5defc00a6|77691713|147951465',old):self.assertIn(key,dart)
 def test_native_transcript_unicode_pcm_and_release(self):
  self.assertEqual(self.run_job(),0);rows=json.loads(self.out.read_text())['segments'];self.assertEqual(rows[0],{'start':0,'end':.5,'text':'日本語 → test'});self.assertEqual(rows[1]['end'],1);self.assertEqual(self.lib.fixture_live(),0)
  self.assertEqual(self.run_job(),-12)
 def test_empty_result_and_bad_timestamp(self):
  self.assertEqual(self.run_job('silent'),0);self.assertEqual(json.loads(self.out.read_text()),{'segments':[],'tail_trimmed':0,'tail_discarded':0});self.out.unlink()
  self.assertEqual(self.run_job('bad'),0);self.assertEqual(json.loads(self.out.read_text())['tail_trimmed'],1);self.assertEqual(self.lib.fixture_live(),0)
 def test_fail_and_invalid_pcm(self):
  self.assertEqual(self.run_job('fail'),-2);self.assertFalse(self.out.exists());self.assertEqual(self.lib.fixture_live(),0)
  self.wav.write_bytes(self.wav.read_bytes()[:-1]);self.assertEqual(self.run_job(),-15);self.assertFalse(self.out.exists())
 def test_cancel_and_concurrent_rejection(self):
  with ThreadPoolExecutor(1) as pool:
   job=pool.submit(self.run_job,'slow');deadline=time.monotonic()+2
   while self.lib.fixture_live()!=1 and time.monotonic()<deadline:time.sleep(.01)
   self.assertEqual(self.lib.fixture_live(),1);self.assertEqual(self.run_job('model',self.job/'other.json'),-11);self.cancel.write_text('cancel');self.assertEqual(job.result(timeout=3),1)
  self.assertFalse(self.out.exists());self.assertEqual(self.lib.fixture_live(),0);self.cancel.unlink();self.assertEqual(self.run_job(),0)
 def test_pre_cancel(self):
  prior=self.lib.fixture_loaded();self.cancel.write_text('cancel');self.assertEqual(self.run_job(),1);self.assertEqual(prior,self.lib.fixture_loaded())
 def test_apk_contract(self):
  B=runpy.run_path(str(A/'whisper_build272.py'));apk=self.job/'test.apk'
  with zipfile.ZipFile(apk,'w') as z:z.writestr('assets/avs-whisper-commit.txt',B['COMMIT'])
  with zipfile.ZipFile(apk) as z:self.assertRaises(RuntimeError,B['verify'],z)
  with zipfile.ZipFile(apk,'a') as z:z.writestr('lib/arm64-v8a/'+B['LIB'],b'\x7fELF\x02\x01'+bytes(12)+b'\xb7\x00');z.writestr('assets/avs-whisper-LICENSE.txt','fixture')
  with zipfile.ZipFile(apk) as z:B['verify'](z)
if __name__=='__main__':unittest.main(verbosity=2)
