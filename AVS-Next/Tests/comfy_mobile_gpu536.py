"""Real host ctypes/compiled fixture and CPU Tensor tests; not mobile/GPU proof."""
import ctypes, hashlib, importlib, io, json, os, shutil, subprocess, sys, tempfile, threading, time, types, unittest
from pathlib import Path
from unittest.mock import patch
from PIL import Image
import torch
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python';sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_backend507 as b

class Tests(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.temp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.temp.cleanup);root=Path(cls.temp.name)
  buf=io.BytesIO();Image.new('RGB',(256,256),(10,20,30)).save(buf,format='PNG')
  payload=','.join(map(str,buf.getvalue()))
  code=r'''
#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include <unistd.h>
static const unsigned char png[]={PAYLOAD};
static int save(const char *p,const char *s){FILE *f=fopen(p,"wb");if(!f)return -1;fputs(s,f);return fclose(f);}
int avs_whisper_job272_abi(){return 272;}int avs_whisper_gpu530_abi(){return 530;}
int avs_whisper_gpu530(const char*m,const char*w,const char*o,const char*c){FILE*f=fopen(w,"rb");if(!f)return -1;char h[4];fread(h,1,4,f);fclose(f);if(memcmp(h,"RIFF",4))return -2;return save(o,"{\"segments\":[{\"start\":0,\"end\":0.1,\"text\":\"fixture\"}]}");}
int avs_llama_job274_abi(){return 274;}int avs_llama_gpu529_abi(){return 529;}
int avs_llama_gpu529(const char*m,const char*s,const char*p,const char*o,const char*c,int l){if(!strstr(p,"/no_think")||l<1||l>512)return -20;if(strstr(p,"cancel")){for(int j=0;j<100;j++){if(access(c,F_OK)==0)return -2;usleep(20000);}return -9;}if(strstr(p,"truncated"))return 1;return save(o,"fixture answer");}
int avs_llama_context551_abi(){return 551;}
int avs_llama_context551(const char*m,const char*s,const char*p,const char*o,const char*c,int l,int gpu){if(gpu!=1||l<1||l>4096)return -20;if(l<=512)return avs_llama_gpu529(m,s,p,o,c,l);return save(o,"extended fixture answer");}
int avs_diffusion_e11_abi(){return 11003;}int avs_diffusion_graph_abi(){return 1;}int avs_diffusion_job290_abi(){return 290;}
int avs_diffusion_e11_backend(const char*p,char*o,int n){snprintf(o,n,"%s0",p);return 0;}
int avs_diffusion_job290(const char*m,const char*p,const char*n,const char*o,const char*c,const char*b,int w,int h,int steps,int64_t seed,int t,int g,float cfg,int sa,int sc,char*e,int z){if(w!=256||h!=256||seed!=((int64_t)1<<40)||cfg!=7.0f||g!=0||strcmp(b,"vulkan"))return -5;FILE*f=fopen(o,"wb");if(!f)return -6;fwrite(png,1,sizeof png,f);fclose(f);return 1;}
'''.replace('PAYLOAD',payload)
  (root/'fixture.c').write_text(code);subprocess.run(['cc','-shared','-fPIC','-o',str(root/'fixture.so'),str(root/'fixture.c')],check=True);cls.lib=ctypes.CDLL(str(root/'fixture.so'))
 def setUp(self):
  t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.ai=Path(t.name)/'ai-runtime';self.ai.mkdir();self.up=self.ai/'comfy-upstream-v1';self.up.mkdir();self.session=self.ai/'comfy-mobile-backend507/session-test';self.session.mkdir(parents=True);self.tree=self.session/'upstream';self.tree.mkdir();self.data=self.session/'data';self.data.mkdir();self.sources={k:(A/v).read_text() for k,v in {'bridge':'comfy_mobile_gpu536.py','whisper_helpers':'comfy_whisper532.py','diffusion_helpers':'comfy_diffusion533.py'}.items()};self.req={'approved':True,'op':'mobile_backend_session508','root':str(self.up),'native_sources536':self.sources}
  with patch.object(b.sys,'platform','android'):self.assertEqual(b.install_mobile_nodes536(self.session,self.req,self.tree,self.data,[]),[b.NATIVE_FOLDER536])
  package=self.data/'custom_nodes'/b.NATIVE_FOLDER536
  sys.path.insert(0,str(package.parent));self.addCleanup(sys.path.remove,str(package.parent));self.mod=importlib.import_module(b.NATIVE_FOLDER536);self.bridge=importlib.import_module(b.NATIVE_FOLDER536+'.bridge');self.addCleanup(self.unload)
  self.stop=threading.Event();self.mm=types.SimpleNamespace(processing_interrupted=self.stop.is_set,throw_exception_if_processing_interrupted=self.interrupt,unload_all_models=lambda:None,soft_empty_cache=lambda:None)
  mock=patch.dict(sys.modules,{'comfy':types.SimpleNamespace(model_management=self.mm)});mock.start();self.addCleanup(mock.stop)
  mock=patch.object(self.bridge,'library',return_value=self.lib);mock.start();self.addCleanup(mock.stop)
  self.llama=self.model('llama','bundled274',274,'gguf',b'GGUF'+bytes(32));self.diff=self.model('diffusion','bundled289',289,'safetensors',(2).to_bytes(8,'little')+b'{}'+bytes(16))
  self.whisper=self.model('whisper','bundled272',272,'bin',b'fixture model',whisper=True)
 def unload(self):
  for n in list(sys.modules):
   if n==b.NATIVE_FOLDER536 or n.startswith(b.NATIVE_FOLDER536+'.'):sys.modules.pop(n,None)
 def interrupt(self):
  if self.stop.is_set():raise RuntimeError('interrupted')
 def model(self,kind,folder,abi,ext,raw,whisper=False):
  root=self.ai/kind/folder;root.mkdir(parents=True);sha=hashlib.sha256(raw).hexdigest();p=root/(sha+'.'+ext);p.write_bytes(raw);r={'abi':abi,'backend':'vulkan'}
  if whisper:r['name']='tiny';self.bridge.FIXED_WHISPER={'tiny':(len(raw),sha)}
  else:r['model']={'file':'fixture.'+ext,'size':len(raw),'sha':sha,'source':'local'}
  (root/'model-selection.json').write_text(json.dumps(r));return p
 def node(self,n):return self.mod.NODE_CLASS_MAPPINGS[n]()
 def test_catalog(self):
  self.assertEqual(set(self.mod.NODE_CLASS_MAPPINGS),set(b.NATIVE_CLASSES536));self.assertEqual(self.node('AVSNativeLlm534').INPUT_TYPES()['required']['backend'],(['vulkan'],))
 def test_whisper(self):
  text,segments=self.node('AVSNativeWhisper532').transcribe({'waveform':torch.zeros(1,2,3200),'sample_rate':16000});self.assertEqual(text,'fixture');self.assertEqual(json.loads(segments)['segments'][0]['end'],.1)
 def local_whisper542(self,raw=b'lmgg'+bytes(80),backend='vulkan'):
  root=self.whisper.parent;sha=hashlib.sha256(raw).hexdigest();model=root/(sha+'.bin');model.write_bytes(raw)
  row={'abi':272,'backend':backend,'name':'local','model':{'source':'local','file':'ggml-large-v3-turbo.bin','size':len(raw),'sha':sha}}
  (root/'model-selection.json').write_text(json.dumps(row));return model,row
 def test_local_whisper_gpu542(self):
  model,row=self.local_whisper542();self.assertEqual(self.bridge.profile(self.ai,'whisper','vulkan'),(model,row,row['model']['sha']))
  text,segments=self.node('AVSNativeWhisper532').transcribe({'waveform':torch.zeros(1,2,3200),'sample_rate':16000});self.assertEqual(text,'fixture');self.assertEqual(json.loads(segments)['segments'][0]['end'],.1)
 def test_local_whisper_metal542(self):
  model,row=self.local_whisper542(backend='metal');nodes=self.bridge.build_nodes(self.ai,self.session,'metal');self.assertEqual(self.bridge.profile(self.ai,'whisper','metal')[0],model)
  # Run through the same ABI fixture.
  node=nodes['AVSNativeWhisper532']()
  self.assertEqual(node.transcribe({'waveform':torch.zeros(1,1,3200),'sample_rate':16000})[0],'fixture')
 def test_local_whisper_invalid_magic542(self):
  self.local_whisper542(b'GGUF'+bytes(80))
  with self.assertRaisesRegex(ValueError,'GGML'):self.bridge.profile(self.ai,'whisper','vulkan')
 def test_local_whisper_tamper542(self):
  model,row=self.local_whisper542();model.write_bytes(b'lmgg'+bytes([1])*80)
  with self.assertRaisesRegex(ValueError,'SHA-256'):self.bridge.profile(self.ai,'whisper','vulkan')
 def test_local_whisper_bad_descriptor542(self):
  model,row=self.local_whisper542();path=model.parent/'model-selection.json'
  for change in ({'sha':'../bad'},{'size':True},{'source':'remote'},{'file':'bad.gguf'},{'path':str(model)}):
   bad=dict(row,model=dict(row['model'],**change));path.write_text(json.dumps(bad))
   with self.assertRaises(ValueError):self.bridge.profile(self.ai,'whisper','vulkan')
 def test_local_whisper_wrong_backend542(self):
  self.local_whisper542(backend='cpu')
  with self.assertRaisesRegex(ValueError,'no CPU fallback'):self.bridge.profile(self.ai,'whisper','vulkan')
 def test_local_whisper_link542(self):
  model,row=self.local_whisper542();raw=model.read_bytes();model.unlink();target=model.parent/'outside.bin';target.write_bytes(raw);model.symlink_to(target)
  with self.assertRaisesRegex(ValueError,'linked'):self.bridge.profile(self.ai,'whisper','vulkan')
 def test_llama(self):
  text,receipt=self.node('AVSNativeLlm534').generate('sys','hello','vulkan',32);self.assertEqual(text,'fixture answer');self.assertFalse(json.loads(receipt)['gpu_kernel_proof']);self.assertFalse((self.session/'avs-native-active536').exists())
 def test_extended_llama551(self):
  node=self.node('AVSNativeLlm534');self.assertEqual(node.INPUT_TYPES()['required']['max_tokens'][1]['max'],4096)
  self.assertEqual(node.generate('sys','hello','vulkan',4096)[0],'extended fixture answer')
  with self.assertRaises(ValueError):node.generate('sys','hello','vulkan',4097)
 def test_legacy_llama551(self):
  class Legacy:
   def __getattr__(inner,name):
    if name.startswith('avs_llama_context551'):raise AttributeError(name)
    return getattr(self.lib,name)
  node=self.node('AVSNativeLlm534')
  with patch.object(self.bridge,'library',return_value=Legacy()):
   self.assertEqual(node.generate('sys','hello','vulkan',32)[0],'fixture answer')
   with self.assertRaisesRegex(RuntimeError,'ABI 551'):node.generate('sys','hello','vulkan',1024)
 def test_diffusion(self):
  (image,)=self.node('AVSNativeDiffusion533').generate('prompt','',256,256,2,1<<40);self.assertEqual(tuple(image.shape),(1,256,256,3));self.assertAlmostEqual(float(image[0,0,0,0]),10/255,places=6)
 def test_cpu_and_model_tamper(self):
  p=self.llama.parent/'model-selection.json';r=json.loads(p.read_text());r['backend']='cpu';p.write_text(json.dumps(r));node=self.node('AVSNativeLlm534')
  with self.assertRaisesRegex(ValueError,'no CPU fallback'):node.generate('','hello','vulkan',32)
  r['backend']='vulkan';p.write_text(json.dumps(r));self.llama.write_bytes(b'GGUF'+bytes([1])*32)
  with self.assertRaisesRegex(ValueError,'SHA-256'):node.generate('','hello','vulkan',32)
 def test_interruption(self):
  timer=threading.Timer(.3,self.stop.set);timer.start()
  try:
   start=time.monotonic()
   with self.assertRaisesRegex(RuntimeError,'interrupted|stopped'):self.node('AVSNativeLlm534').generate('','cancel','vulkan',32)
   self.assertLess(time.monotonic()-start,1.8)
  finally:timer.join()
  self.assertFalse((self.session/'avs-native-active536').exists());self.assertFalse(list(self.session.glob('native536-*')))
 def test_truncation_and_bad_backend(self):
  node=self.node('AVSNativeLlm534')
  with self.assertRaisesRegex(RuntimeError,'truncated'):node.generate('','truncated','vulkan',32)
  with self.assertRaises(ValueError):node.generate('','hello','cpu',32)
 def test_approval_and_collision(self):
  with patch.object(b.sys,'platform','android'):
   for r in [dict(self.req,approved=False),dict(self.req,op='mobile_backend507'),dict(self.req,manager515=True)]:
    with self.assertRaises(ValueError):b.install_mobile_nodes536(self.session,r,self.tree,self.data,[])
   with self.assertRaises(ValueError):b.install_mobile_nodes536(self.session,self.req,self.tree,self.data,[b.NATIVE_FOLDER536])
 def test_ios_package(self):
  shutil.rmtree(self.data/'custom_nodes');self.unload()
  with patch.object(b.sys,'platform','ios'):b.install_mobile_nodes536(self.session,self.req,self.tree,self.data,[])
  m=importlib.import_module(b.NATIVE_FOLDER536);self.assertEqual(m.NODE_CLASS_MAPPINGS['AVSNativeLlm534'].INPUT_TYPES()['required']['backend'],(['metal'],))
 def test_install_does_not_execute_sources(self):
  shutil.rmtree(self.data/'custom_nodes');sources=dict(self.sources,bridge='raise RuntimeError("not executed")')
  with patch.object(b.sys,'platform','android'):b.install_mobile_nodes536(self.session,dict(self.req,native_sources536=sources),self.tree,self.data,[])
  self.assertTrue((self.data/'custom_nodes'/b.NATIVE_FOLDER536/'bridge.py').exists())
 def test_session_stop_marker(self):
  timer=threading.Timer(.2,lambda:(self.session/'stop521').touch());timer.start()
  try:
   with self.assertRaisesRegex(RuntimeError,'stopped'):self.node('AVSNativeLlm534').generate('','cancel','vulkan',32)
  finally:timer.join()
  self.assertFalse(list(self.session.glob('native536-*')))
if __name__=='__main__':unittest.main()
