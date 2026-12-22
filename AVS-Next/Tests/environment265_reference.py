"""Compile the exact legacy bridge against a test-only sd API. No real SD inference.
Exercise receipt, partial download, native call, output pixels, cancel, model selection.
"""
import hashlib,json,os,pathlib,runpy,shutil,struct,subprocess,tempfile,threading,time,unittest,zlib,sys
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSETS=ROOT/'Flutter/assets/environment';D=runpy.run_path(str(ASSETS/'diffusion_job.py'));G=D['generate'].__globals__
HEADER=r'''
#pragma once
#include <cstdint>
#include <cstddef>
#include <cstdlib>
#include <atomic>
#include <thread>
#include <chrono>
#include <cstring>
struct sd_ctx_t {std::atomic<bool> cancelled{false};};
struct sd_image_t {int width,height,channel;uint8_t* data;};
struct sd_audio_t {int sample_count;};
struct sd_ctx_params_t {const char *model_path,*diffusion_model_path,*t5xxl_path,*vae_path,*backend,*params_backend;int n_threads;bool enable_mmap,eager_load,auto_fit;};
enum {EULER_SAMPLE_METHOD=0,EULER_A_SAMPLE_METHOD=1,DISCRETE_SCHEDULER=0,KARRAS_SCHEDULER=1};
struct sample_t {int sample_steps,sample_method,scheduler;struct {float txt_cfg;} guidance;};struct tiling_t {bool enabled;};
struct sd_img_gen_params_t {const char *prompt,*negative_prompt;int width,height;int64_t seed;int batch_count;sample_t sample_params;tiling_t vae_tiling_params;};
struct sd_vid_gen_params_t {const char *prompt,*negative_prompt;int width,height;int64_t seed;int video_frames,fps;sample_t sample_params;tiling_t vae_tiling_params;};
using callback=void(*)(int,int,float,void*);static callback cb=nullptr;static void* data=nullptr;
inline size_t sd_list_devices(char* out,size_t size){const char* rows="Vulkan0\tfixture\nMetal0\tfixture\n";size_t n=strlen(rows);if(out&&size>n)memcpy(out,rows,n+1);return n;}
inline void sd_set_progress_callback(callback c,void* p){cb=c;data=p;}
inline void sd_ctx_params_init(sd_ctx_params_t* p){*p={};}
inline void sd_img_gen_params_init(sd_img_gen_params_t* p){*p={};}
inline void sd_vid_gen_params_init(sd_vid_gen_params_t* p){*p={};}
inline sd_ctx_t* new_sd_ctx(sd_ctx_params_t* p){return p->model_path&&*p->model_path?new sd_ctx_t():nullptr;}
inline void free_sd_ctx(sd_ctx_t* p){delete p;}
inline void free_sd_images(sd_image_t* p,int n){for(int i=0;i<n;i++)free(p[i].data);delete[] p;}
inline void free_sd_audio(sd_audio_t* p){delete p;}
#define SD_CANCEL_ALL 0
inline void sd_cancel_generation(sd_ctx_t* p,int){p->cancelled=true;}
inline bool sd_ctx_supports_image_generation(sd_ctx_t*){return true;}
inline bool sd_ctx_supports_video_generation(sd_ctx_t*){return false;}
inline int sd_get_default_sample_method(sd_ctx_t*){return 1;}
inline int sd_get_default_scheduler(sd_ctx_t*,int){return 1;}
inline bool generate_video(sd_ctx_t*,sd_vid_gen_params_t*,sd_image_t**,int*,sd_audio_t**){return false;}
inline bool generate_image(sd_ctx_t* c,sd_img_gen_params_t* p,sd_image_t** r,int* n){
 if(std::strcmp(p->prompt,"landscape")==0 && (p->sample_params.sample_method!=EULER_A_SAMPLE_METHOD||p->sample_params.scheduler!=KARRAS_SCHEDULER||p->sample_params.guidance.txt_cfg!=6.5f||p->width!=512||p->height!=384||p->seed!=123||p->sample_params.sample_steps!=12||std::strcmp(p->negative_prompt,"blur")!=0))return false;
 if(std::strcmp(p->prompt,"override")==0 && (p->sample_params.sample_method!=EULER_SAMPLE_METHOD||p->sample_params.scheduler!=DISCRETE_SCHEDULER||p->sample_params.guidance.txt_cfg!=9.0f))return false;
 for(int i=0;i<p->sample_params.sample_steps;i++){if(c->cancelled)return false;if(cb)cb(i+1,p->sample_params.sample_steps,0,data);std::this_thread::sleep_for(std::chrono::milliseconds(25));}
 *n=1;*r=new sd_image_t[1];auto& a=**r;a.width=p->width;a.height=p->height;a.channel=3;a.data=(uint8_t*)malloc(a.width*a.height*3);for(int i=0;i<a.width*a.height;i++){a.data[i*3]=16;a.data[i*3+1]=32;a.data[i*3+2]=48;}return true;}
'''
class Tests(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.r=pathlib.Path(cls.tmp.name);src=cls.r/'sd';(src/'include').mkdir(parents=True);(src/'include/stable-diffusion.h').write_text(HEADER);(src/'CMakeLists.txt').write_text('add_library(stable-diffusion INTERFACE)\n');build=cls.r/'build'
  subprocess.run(['cmake','-S',str(ASSETS/'diffusion'),'-B',str(build),'-DAVS_SD_SOURCE='+str(src)],check=True,stdout=subprocess.DEVNULL,timeout=60)
  subprocess.run(['cmake','--build',str(build),'--target','avs_diffusion','--parallel','2'],check=True,stdout=subprocess.DEVNULL,timeout=90)
  cls.lib=build/D['library_name']('linux-x64');cls.stop=threading.Event()
  cls.data=struct.pack('<Q',2)+b'{}'+b'1234567890';cls.m=dict(repo=D['CANDIDATES'][0][0],file=D['CANDIDATES'][0][1],license='creativeml-openrail-m',revision='a'*40,sha=hashlib.sha256(cls.data).hexdigest(),size=len(cls.data));cls.req=dict(prompt='sample',negative='',width=256,height=256,steps=2,seed=42)
 @classmethod
 def tearDownClass(cls):cls.tmp.cleanup()
 def test_descriptor(self):
  m=self.m;raw=dict(id=m['repo'],private=False,gated=False,sha=m['revision'],cardData={'license':m['license']},siblings=[dict(rfilename=m['file'],lfs=dict(size=m['size'],sha256=m['sha']))]);self.assertEqual(D['descriptor'](json.dumps(raw),m['repo'],m['file']),m)
  for field,value in [('private',True),('gated',True),('cardData',{'license':'other'})]:
   with self.assertRaises(ValueError):D['descriptor'](json.dumps(dict(raw,**{field:value})),m['repo'],m['file'])
 def test_resume_reuse(self):
  with tempfile.TemporaryDirectory() as t:
   root=pathlib.Path(t);p=D['model_path'](root,self.m);part=p.with_suffix('.safetensors.part');part.write_bytes(self.data[:7]);data=self.data
   import io
   class Response(io.BytesIO):
    status=206;headers={'Content-Range':f'bytes 7-{len(data)-1}/{len(data)}','Content-Length':str(len(data)-7)}
   class Opener:
    def open(self,req,timeout):
     assert req.get_header('Range')=='bytes=7-';return Response(data[7:])
   with patch.object(G['urllib'].request,'build_opener',return_value=Opener()):self.assertEqual(D['acquire'](root,self.m,self.stop).read_bytes(),data)
   self.assertEqual(D['acquire'](root,self.m,self.stop),p);p.write_bytes(b'x'*len(data));self.assertRaises(ValueError,D['verify_model'],root,self.m)
 def test_runtime_and_model_job(self):
  with tempfile.TemporaryDirectory() as t:
   r=pathlib.Path(t);root=r/'runtime';root.mkdir();stage=r/'stage';stage.mkdir();lib=stage/self.lib.name;shutil.copy2(self.lib,lib);G['M']['publish'](stage,root/D['RUNTIME_REVISION'],D['RUNTIME_REVISION'],lib)
   self.assertEqual(D['runtime'](root,'linux-x64').name,self.lib.name);D['install'](root,'linux-x64',self.stop)
   models=r/'models';models.mkdir();D['model_path'](models,self.m).write_bytes(self.data);job=r/'job';job.mkdir()
   with patch.dict(G,{'discover':lambda _:self.m,'available_memory':lambda:32*1024**3}):
    D['main'](root,'linux-x64',models,job,'setup',self.stop);self.assertEqual(json.loads((root/'model.json').read_text()),self.m);(job/'request.json').write_text(json.dumps(self.req));D['main'](root,'linux-x64',models,job,'generate',self.stop)
   png=(job/'image.png').read_bytes();pos=8;idat=[]
   while pos<len(png):
    n=struct.unpack_from('>I',png,pos)[0]
    if png[pos+4:pos+8]==b'IDAT':idat.append(png[pos+8:pos+8+n])
    pos+=n+12
   self.assertEqual(zlib.decompress(b''.join(idat)),(b'\0'+b'\x10\x20\x30'*256)*256)
   bad=r/'bad-library';bad.write_bytes(b'bad');bad.replace(D['runtime'](root,'linux-x64'));self.assertRaises(ValueError,D['runtime'],root,'linux-x64')
 def test_cancel_and_limits(self):
  with tempfile.TemporaryDirectory() as t:
   r=pathlib.Path(t);model=r/'test.safetensors';model.write_bytes(self.data);stop=threading.Event();timer=threading.Timer(.12,stop.set);timer.start()
   try:
    with patch.dict(G,{'available_memory':lambda:32*1024**3}):
     with self.assertRaisesRegex(RuntimeError,'cancelled'):D['generate'](self.lib,model,dict(self.req,steps=30),r/'out.png',stop)
   finally:timer.join()
   self.assertRaises(ValueError,D['request'],dict(self.req,width=513));D['memory_guard'](1024,1024)
 def test_build_cancel(self):
  stop=threading.Event();timer=threading.Timer(.15,stop.set);timer.start();before=time.monotonic()
  try:
   with self.assertRaisesRegex(RuntimeError,'cancelled'):D['run']([sys.executable,'-c','import time;time.sleep(30)'],stop,60)
  finally:timer.join()
  self.assertLess(time.monotonic()-before,5)
 def test_wiring(self):
  lib=ROOT/'Flutter/lib';self.assertIn("setupDiffusion(context,model:true,requestedBackend:'cpu')",(lib/'environment_setup.dart').read_text());self.assertIn('await a.generateDiffusion',(lib/'generation_docks.dart').read_text());self.assertIn('_diffusion?.cancel()',(lib/'ai_production.dart').read_text());self.assertIn('compileInternalWorkflow(w,n,p)',(lib/'generation_docks.dart').read_text());self.assertIn('modelAlias:alias',(lib/'generation_docks.dart').read_text());self.assertIn("setup['runtime']==revision",(lib/'environment_diffusion.dart').read_text())
  for name in ('AvsBackendE11d.h','AvsMediaE11.cpp'):
   old=pathlib.Path('/tmp/avs/Source/Common/NativeGeneration383')/name
   if old.exists():self.assertEqual((ASSETS/'diffusion'/name).read_bytes(),old.read_bytes().replace(b'../../Common/',b'') if name=='AvsMediaE11.cpp' else old.read_bytes())
 def test_legacy_graph_native_parameters(self):
  source=pathlib.Path('/tmp/avs/Source/Common/StudioWorkflowExecuteR103.cs')
  # Fixture port, with a supported exact model alias rather than the legacy dummy.
  raw=(ROOT/'Tests/fixtures/diffusion_graph271.json').read_text()
  if source.exists():self.assertEqual(raw.strip(),source.read_text().split('internal const string Fixture="""')[1].split('""";')[0].strip())
  graph=json.loads(raw);graph['1']['inputs']['ckpt_name']=self.m['file']
  compiler=runpy.run_path(str(ROOT/'Flutter/assets/ai_runtime/workflow.py'))['compile_graph']
  recipe=compiler(json.dumps(graph));self.assertEqual((recipe['cfg'],recipe['sampler'],recipe['scheduler']),(6.5,'euler_a','karras'))
  with tempfile.TemporaryDirectory() as t:
   r=pathlib.Path(t);model=r/'model.safetensors';model.write_bytes(self.data)
   with patch.dict(G,{'available_memory':lambda:32*1024**3}):
    out=r/'graph.png';D['generate'](self.lib,model,recipe,out,self.stop);D['png_check'](out,512,384)
    png=out.read_bytes();self.assertEqual(png[16:24],struct.pack('>II',512,384));pos=8;parts=[]
    while pos<len(png):
     length=struct.unpack_from('>I',png,pos)[0]
     if png[pos+4:pos+8]==b'IDAT':parts.append(png[pos+8:pos+8+length])
     pos+=length+12
    self.assertEqual(zlib.decompress(b''.join(parts)),(b'\0'+b'\x10\x20\x30'*512)*384)
    graph['5']['inputs'].update(cfg=9,sampler_name='euler',scheduler='normal');over=compiler(json.dumps(graph),'2','override');D['generate'](self.lib,model,over,r/'override.png',self.stop);D['png_check'](r/'override.png',512,384)
   for k,v in [('model','unknown.safetensors'),('cfg',float('nan')),('sampler','unknown'),('scheduler','unknown')]:
    with self.assertRaises(ValueError):D['request'](dict(recipe,**{k:v}))
   with self.assertRaises(ValueError):D['request'](dict(recipe,extra=True))
   graph['5']['inputs']['denoise']=.5
   with self.assertRaises(ValueError):compiler(json.dumps(graph))
 def test_batch_recipes_native_fixture(self):
  from environment298_graph_batch import batch
  graph=batch();graph['1']['inputs']['ckpt_name']=self.m['file'];graph['sample2']['inputs'].update(cfg=9,sampler_name='euler',scheduler='normal');graph['p2']={'class_type':'CLIPTextEncode','inputs':{'text':'override','clip':['1',1]}};graph['sample2']['inputs']['positive']=['p2',0]
  plan=runpy.run_path(str(ROOT/'Flutter/assets/ai_runtime/workflow.py'))['compile_batch_graph'](json.dumps(graph));self.assertEqual(len(plan['outputs']),2)
  with tempfile.TemporaryDirectory() as t:
   r=pathlib.Path(t);model=r/'model.safetensors';model.write_bytes(self.data)
   with patch.dict(G,{'available_memory':lambda:32*1024**3}):
    for i,o in enumerate(plan['outputs']):
     recipe=o['recipe'];out=r/f'batch-{i}.png';D['generate'](self.lib,model,recipe,out,self.stop);D['png_check'](out,recipe['width'],recipe['height'])
 def test_graph_cancel(self):
  with tempfile.TemporaryDirectory() as t:
   r=pathlib.Path(t);model=r/'model.safetensors';model.write_bytes(self.data);stop=threading.Event();timer=threading.Timer(.15,stop.set);timer.start()
   try:
    with patch.dict(G,{'available_memory':lambda:32*1024**3}):
     with self.assertRaisesRegex(RuntimeError,'cancelled'):D['generate'](self.lib,model,dict(self.req,model=self.m['file'],cfg=6.5,sampler='euler_a',scheduler='karras',steps=30),r/'out.png',stop)
    self.assertFalse((r/'out.png').exists())
   finally:timer.join()
 def test_exact_checkpoint_and_failed_switch(self):
  with tempfile.TemporaryDirectory() as t:
   r=pathlib.Path(t);root=r/'runtime';root.mkdir();stage=r/'stage';stage.mkdir();lib=stage/self.lib.name;shutil.copy2(self.lib,lib);G['M']['publish'](stage,root/D['RUNTIME_REVISION'],D['RUNTIME_REVISION'],lib)
   models=r/'models';models.mkdir();D['model_path'](models,self.m).write_bytes(self.data);job=r/'job';job.mkdir()
   other=D['CANDIDATES'][1][1];record=root/'model.json';record.write_text(json.dumps(self.m));old=record.read_bytes()
   (job/'request.json').write_text(json.dumps(dict(self.req,model=other,cfg=6.5,sampler='euler_a',scheduler='karras')))
   with self.assertRaisesRegex(ValueError,'Graph checkpoint mismatch'):D['main'](root,'linux-x64',models,job,'generate',self.stop)
   self.assertFalse((job/'image.png').exists())
   (job/'setup.json').write_text(json.dumps({'model':other}))
   with patch.dict(G,{'discover':lambda stop,alias:self.m}):
    with self.assertRaisesRegex(ValueError,'Graph checkpoint mismatch'):D['main'](root,'linux-x64',models,job,'setup',self.stop)
   self.assertEqual(record.read_bytes(),old)
   changed=dict(self.m,repo=D['CANDIDATES'][1][0],file=other)
   with patch.dict(G,{'discover':lambda stop,alias:changed,'available_memory':lambda:32*1024**3}):
    D['main'](root,'linux-x64',models,job,'setup',self.stop)
    self.assertEqual(json.loads(record.read_text())['file'],other)
    D['main'](root,'linux-x64',models,job,'generate',self.stop)
    D['png_check'](job/'image.png',256,256)
   self.assertNotEqual(D['RUNTIME_REVISION'],D['COMMIT'])
if __name__=='__main__':unittest.main(verbosity=2)
