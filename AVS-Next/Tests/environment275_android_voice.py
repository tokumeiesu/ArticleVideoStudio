"""Actual C adapter, fixture CORE ABI and actual Kotlin/JVM asset extraction.
No official runtime/model, NDK, Android or Dart execution is implied."""
import ctypes as C, hashlib, pathlib, subprocess, tempfile, unittest, zipfile, sys, shutil, struct
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Adapters/Android';sys.path.insert(0,str(A))
import voice_stage275 as stage, voice_build275 as build
FIXTURE=r'''
#include <stdint.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
typedef struct {const char *filename;} OrtOptions;
typedef struct {int32_t mode;uint16_t threads;} InitOptions;
typedef struct {bool upspeak;} Options;
static int count,fail;
int fixture_live(void){return count;}
void fixture_fail(int f){fail=f;}
static void *alloc(void){count++;return malloc(1);}
static void release(void*p){if(p){count--;free(p);}}
const char *voicevox_get_version(void){return fail==1?"0.17.0":"0.16.4";}
int voicevox_onnxruntime_load_once(OrtOptions opts,const void **out){static int ort;if(strcmp(opts.filename,"libvoicevox_onnxruntime.so")||fail==2)return 29;*out=&ort;return 0;}
int voicevox_open_jtalk_rc_new(const char*p,void**o){if(fail==3)return 1;*o=alloc();return 0;}
void voicevox_open_jtalk_rc_delete(void*p){release(p);}
int voicevox_synthesizer_new(const void*ort,const void*j,InitOptions opts,void**out){if(!ort||!j||opts.mode!=1||opts.threads!=4||fail==4)return 4;*out=alloc();return 0;}
void voicevox_synthesizer_delete(void*p){release(p);}
int voicevox_voice_model_file_open(const char*p,void**out){if(fail==5)return 16;*out=alloc();return 0;}
void voicevox_voice_model_file_delete(void*p){release(p);}
int voicevox_synthesizer_load_voice_model(const void*s,const void*m){return fail==6?8:0;}
static char *copy(const char*s){char*p=malloc(strlen(s)+1);strcpy(p,s);count++;return p;}
char *voicevox_voice_model_file_create_metas_json(const void*m){return copy("[{\"name\":\"ずんだもん\",\"styles\":[{\"id\":3,\"name\":\"ノーマル\",\"type\":\"talk\"}]}]");}
int voicevox_synthesizer_create_audio_query(const void*s,const char*t,uint32_t style,char**out){if(style!=3||strcmp(t,"こんにちは。")||fail==7)return 6;*out=copy("{\"speedScale\":1,\"volumeScale\":1}");return 0;}
void voicevox_json_free(char*p){release(p);}
void voicevox_wav_free(uint8_t*p){release(p);}
int voicevox_synthesizer_synthesis(const void*s,const char*q,uint32_t style,Options opt,uintptr_t *len,uint8_t**out){if(style!=3||!opt.upspeak||!strstr(q,"1.5")||!strstr(q,"0.5"))return 14;
 *len=46;*out=calloc(1,46);count++;uint8_t b[]={82,73,70,70,38,0,0,0,87,65,86,69,102,109,116,32,16,0,0,0,1,0,1,0,192,93,0,0,128,187,0,0,2,0,16,0,100,97,116,97,2,0,0,0,32,0};memcpy(*out,b,46);if(fail==8)(*out)[0]=0;return fail==9?8:0;}
'''
class Native(unittest.TestCase):
 LINKED=False
 @classmethod
 def setUpClass(cls):
  cls.t=tempfile.TemporaryDirectory();p=pathlib.Path(cls.t.name);(p/'fixture.c').write_text(FIXTURE.replace('voicevox_onnxruntime_load_once(OrtOptions opts,const void **out)','voicevox_onnxruntime_init_once(const void **out)').replace('strcmp(opts.filename,"libvoicevox_onnxruntime.so")||','') if cls.LINKED else FIXTURE)
  subprocess.run(['cc','-std=c11','-shared','-fPIC',*(['-DAVS_VOICE_LINKED_ORT'] if cls.LINKED else []),'-Wall','-Werror=misleading-indentation',str(ROOT/'Core/native_voice/voice275.c'),str(p/'fixture.c'),'-o',str(p/'voice.so')],check=True)
  cls.l=C.CDLL(str(p/'voice.so'));v=C.c_void_p;pp=C.POINTER(v)
  for name,args,ret in [('open',[C.c_char_p,C.c_char_p,C.c_int,pp],C.c_int),('close',[v],None),('metas',[v],v),('json_free',[v],None),('wav_free',[v],None),('query',[v,C.c_char_p,C.c_uint32,pp],C.c_int),('synth',[v,C.c_char_p,C.c_uint32,C.POINTER(C.c_size_t),pp],C.c_int)]:
   f=getattr(cls.l,'avs_voice275_'+name);f.argtypes=args;f.restype=ret;setattr(cls,name,f)
 @classmethod
 def tearDownClass(cls):cls.t.cleanup()
 def setUp(self):self.l.fixture_fail(0)
 def tearDown(self):self.assertEqual(self.l.fixture_live(),0)
 def session(self,mode=1):
  s=C.c_void_p();self.assertEqual(self.open('日本語辞書'.encode(),b'model',mode,C.byref(s)),0);return s
 def test_metadata_and_release(self):
  s=self.session(0);m=self.metas(s)
  try:self.assertIn('ずんだもん',C.string_at(m).decode());self.assertEqual(self.l.fixture_live(),2)
  finally:self.json_free(m);self.close(s)
 def test_query_wav(self):
  s=self.session();q=C.c_void_p();w=C.c_void_p();n=C.c_size_t()
  try:
   self.assertEqual(self.query(s,'こんにちは。'.encode(),3,C.byref(q)),0);self.assertIn(b'speedScale',C.string_at(q));self.assertEqual(self.synth(s,b'{"speedScale":1.5,"volumeScale":0.5}',3,C.byref(n),C.byref(w)),0)
   self.assertEqual(C.string_at(w,n.value)[44:],b'\x20\x00')
  finally:self.json_free(q);self.wav_free(w);self.close(s)
 def test_partial_failure_cleanup(self):
  for failure in range(1,7):
   self.l.fixture_fail(failure);s=C.c_void_p();self.assertNotEqual(self.open(b'dict',b'model',1,C.byref(s)),0);self.assertFalse(s.value);self.assertEqual(self.l.fixture_live(),0)
  self.l.fixture_fail(0);self.close(self.session())
 def test_busy_and_invalid_input(self):
  s=self.session();other=C.c_void_p();q=C.c_void_p()
  try:self.assertEqual(self.open(b'dict',b'model',1,C.byref(other)),-3);self.assertEqual(self.query(s,b'x'*1601,3,C.byref(q)),-1);self.assertEqual(self.query(s,'こんにちは。'.encode(),999,C.byref(q)),6)
  finally:self.close(s)
  self.close(self.session())
 def test_malformed_wave_freed(self):
  s=self.session()
  try:
   for fail in (8,9):
    self.l.fixture_fail(fail);w=C.c_void_p();n=C.c_size_t();self.assertNotEqual(self.synth(s,b'{"speedScale":1.5,"volumeScale":0.5}',3,C.byref(n),C.byref(w)),0);self.assertFalse(w.value);self.assertEqual(n.value,0);self.assertEqual(self.l.fixture_live(),3)
  finally:self.close(s)
class Assets(unittest.TestCase):
 def test_legacy_source(self):
  old=ROOT.parent/'Source/Adapters/Android/BuildSupport/Prepare-AVS-Voice-E10d.py'
  if old.exists():self.assertEqual(old.read_bytes(),(A/'voice_stage275.py').read_bytes())
  old=ROOT.parent/'Source/Common/StudioSpeechProvidersR141ifix14a.cs';d=(ROOT/'Flutter/lib/bundled_voice.dart').read_text()
  if old.exists():self.assertIn('917e592cae92a02fb7668bd9e168df4e39c8ab2f5302c2be71906c70ec4e2df2',old.read_text())
  self.assertIn('917e592cae92a02fb7668bd9e168df4e39c8ab2f5302c2be71906c70ec4e2df2',d)
  for text in ('setupBundledVoice(context)','bundledVoiceAvailable') :self.assertIn(text,(ROOT/'Flutter/lib/environment_speech.dart').read_text())
  self.assertIn('executeBundledVoice(mode',(ROOT/'Flutter/lib/environment_voice_execution.dart').read_text())
  self.assertIn('bundledVoiceAvailable',(ROOT/'Flutter/lib/speech_docks.dart').read_text())
 def test_apk_gate(self):
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t)/'test.apk';elf=b'\x7fELF\x02\x01'+bytes(10)+struct.pack('<HH',3,183)+bytes(44)
   for bad in (False,True):
    with zipfile.ZipFile(p,'w') as z:
     for n in build.LIBS:z.writestr('lib/arm64-v8a/'+n,elf if not bad else b'bad')
     z.writestr('assets/'+build.ASSET,b'fixture');z.writestr('assets/'+build.ASSET+'.sha256',hashlib.sha256(b'fixture').hexdigest()+'\n');z.writestr('assets/VOICEVOX-LICENSES.zip',b'fixture');z.writestr('assets/VOICEVOX-LICENSE-SOURCES.txt','fixture')
    with zipfile.ZipFile(p) as z:
     if bad:self.assertRaises(RuntimeError,build.verify,z)
     else:build.verify(z)
 def test_dictionary_jvm(self):
  if not shutil.which('kotlinc') or not shutil.which('java'):self.skipTest('Kotlin/JVM unavailable')
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t);a=p/build.ASSET
   with zipfile.ZipFile(a,'w') as z:
    for name in stage.DICT_SIZES:z.writestr(name,'fixture '+name)
   with zipfile.ZipFile(a) as z:(p/(build.ASSET+'.sha256')).write_text(hashlib.sha256(a.read_bytes()).hexdigest()+'\n'+'\n'.join(hashlib.sha256(z.read(n)).hexdigest()+'  '+n for n in z.namelist())+'\n')
   (p/'Runner.kt').write_text('''import java.io.File
fun main(args:Array<String>){val a=File(args[0]);val root=File(a,"日本語");root.mkdir();var reads=0
fun prep()=AvsPythonAssets263.prepareVoice(root){name->if(name.endsWith(".zip"))reads++;File(a,name).inputStream()}
val home=prep();check(reads==1);check(prep()==home&&reads==1);File(home,"sys.dic").writeText("bad");check(prep()==home&&reads==2);check(File(home,"sys.dic").readText()=="fixture sys.dic")
File(home,"sys.dic").writeText("bad2");File(a,"avs-voice-dict-e10d.zip").appendText("bad");check(runCatching{prep()}.isFailure);check(File(home,"sys.dic").readText()=="bad2")
File(a,"avs-voice-dict-e10d.zip.sha256").appendText("0".repeat(64)+"  ../escape\\n");check(runCatching{prep()}.isFailure);println("PASS dictionary restore, reuse and traversal rejection")}
''');subprocess.run(['kotlinc',str(A/'AvsPythonAssets263.kt'),str(p/'Runner.kt'),'-include-runtime','-d',str(p/'runner.jar')],check=True,timeout=90);subprocess.run(['java','-jar',str(p/'runner.jar'),str(p)],check=True,timeout=30)
if __name__=='__main__':unittest.main(verbosity=2)
