"""Owned loopback HTTP and process tests with a fake llama-server, not GPU inference."""
import hashlib,importlib.util,json,os,runpy,shutil,subprocess,sys,tempfile,threading,time,types,unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/environment';BRIDGE=ASSETS.parent/'embedded_python'
N=runpy.run_path(str(BRIDGE/'comfy_llama534.py'));W=runpy.run_path(str(BRIDGE/'comfy_whisper532.py'));J=runpy.run_path(str(ASSETS/'llama_job.py'));L=J['L']
SERVER=r'''
import json,os,sys,time,pathlib
from http.server import HTTPServer,BaseHTTPRequestHandler
args=sys.argv[1:];arg=lambda k:args[args.index(k)+1]
backend='CUDA0' if 'cuda' in pathlib.Path(__file__).parts else 'Vulkan0' if 'vulkan' in pathlib.Path(__file__).parts else 'MTL0'
if '--list-devices' in args:
 print(backend+': fixture (8192 MiB, 1 MiB free)');sys.exit(0)
assert arg('--host')=='127.0.0.1' and arg('-ngl')=='99' and arg('--device')==backend
model=pathlib.Path(arg('-m'));assert model.read_bytes().startswith(b'GGUF');marker=model.parent/'server.pid'
marker.write_text(str(os.getpid()))
class H(BaseHTTPRequestHandler):
 def send(self,d):
  b=json.dumps(d).encode();self.send_response(200);self.send_header('Content-Length',str(len(b)));self.end_headers();self.wfile.write(b)
 def check(self):assert self.headers['Authorization']=='Bearer '+arg('--api-key')
 def do_GET(self):
  self.check();assert self.path=='/health';self.send({'status':'ok'})
 def do_POST(self):
  self.check();r=json.loads(self.rfile.read(int(self.headers['Content-Length'])))
  if self.path=='/apply-template':self.send({'prompt':r['messages'][1]['content']})
  elif self.path=='/tokenize':self.send({'tokens':[1,2]})
  else:
   assert self.path=='/v1/chat/completions' and r['stream'] is False
   p=r['messages'][1]['content']
   if p=='wait':time.sleep(60)
   if p=='mutate':model.write_bytes(b'changed')
   self.send({'choices':[{'finish_reason':'length' if p=='incomplete' else 'stop','message':{'content':'fixture text'}}]})
HTTPServer(('127.0.0.1',int(arg('--port'))),H).serve_forever()
'''
@unittest.skipIf(os.name=='nt','POSIX fake executable fixture')
class Test(unittest.TestCase):
 def setUp(self):
  tmp=tempfile.TemporaryDirectory();self.addCleanup(tmp.cleanup);self.home=Path(tmp.name);self.ai=self.home/'ai';self.beat=self.home/'beat';self.beat.touch();self.assets=self.home/'assets';self.assets.mkdir()
  for n in ('llama_job.py','llama_install.py','aivis_install.py','runtime_install.py','whisper_job.py','inference_budget.py'):shutil.copy2(ASSETS/n,self.assets/n)
  for n in ('comfy_llama534.py','comfy_diffusion533.py','comfy_whisper532.py'):shutil.copy2(BRIDGE/n,self.assets/n)
  self.models=self.ai/'models/llama';self.models.mkdir(parents=True);raw=b'GGUF'+b'x'*40;sha=hashlib.sha256(raw).hexdigest();self.m={'source':'local','file':'test.gguf','sha':sha,'size':len(raw)};self.model=self.models/(sha+'.gguf');self.model.write_bytes(raw);self.marker=self.models/'server.pid'
  self.job=self.home/'job';self.job.mkdir();self.stop=W['Stop532'](self.beat,lambda:None);self.request('hello');self.configure('win-x64','cuda')
 def configure(self,rid,backend):
  self.rid=rid;self.backend=backend;self.root=self.ai/'llama'/rid;self.root.mkdir(parents=True,exist_ok=True);(self.root/'llm-model.json').write_text(json.dumps(self.m))
  sha=L['gpu_assets'](self.root,backend)[0][1] if backend!='metal' else L['ASSETS'][rid][1];target=self.root/'accelerators'/backend/sha if backend!='metal' else self.root/sha;target.mkdir(parents=True,exist_ok=True);name=L['gpu_server_name'](self.root) if backend!='metal' else 'llama-server';self.exe=target/name;self.exe.write_text('#!'+sys.executable+'\n'+SERVER);self.exe.chmod(0o700);(target/'.avs-receipt.json').write_text(json.dumps({'archive_sha256':sha,'server':name,'files':{name:L['digest'](self.exe)}}))
 def request(self,p): (self.job/'request.json').write_text(json.dumps({'messages':[{'role':'system','content':'system'},{'role':'user','content':p}],'max_tokens':32}))
 def execute(self):N['execute534'](self.ai,self.rid,self.assets,self.job,self.beat,self.backend,self.stop)
 def assert_dead(self):
  self.assertTrue(self.marker.is_file());pid=int(self.marker.read_text())
  with self.assertRaises(ProcessLookupError):os.kill(pid,0)
 def test_routes_real_process(self):
  for rid,b in [('win-x64','cuda'),('win-x64','vulkan'),('linux-x64','cuda'),('linux-x64','vulkan'),('linux-arm64','vulkan'),('osx-arm64','metal')]:
   with self.subTest(backend=b):
    self.configure(rid,b);self.execute();text,receipt=N['result534'](J,self.job,self.m,b);self.assertEqual(text,'fixture text');self.assertFalse(json.loads(receipt)['gpu_kernel_proof']);self.assert_dead();(self.job/'result.json').unlink()
 def test_node_contract(self):
  calls=[];comfy=types.ModuleType('comfy');comfy.model_management=types.SimpleNamespace(throw_exception_if_processing_interrupted=lambda:None,unload_all_models=lambda:calls.append('unload'),soft_empty_cache=lambda:calls.append('empty'))
  with patch.dict(sys.modules,{'comfy':comfy}):
   node=N['build_node534'](self.ai,self.rid,self.assets,self.beat,W['Stop532'])();text,r=node.generate('system','hello','cuda',32);self.assertEqual(text,'fixture text');self.assertEqual(calls,['unload','empty']);self.assertFalse((self.home/'avs-native-active532').exists());self.assertEqual(list(self.home.glob('avs-comfy-llama-*')),[]);self.assert_dead()
 def test_explicit_second_device544(self):
  # The server asserts --device CUDA1; it advertises CUDA0 first with more free memory.
  source=SERVER.replace("backend='CUDA0'", "backend='CUDA1'").replace(" print(backend+': fixture (8192 MiB, 1 MiB free)');sys.exit(0)"," print('CUDA0: first (8192 MiB, 4096 MiB free)');print(backend+': fixture (8192 MiB, 1 MiB free)');sys.exit(0)")
  self.exe.write_text('#!'+sys.executable+'\n'+source)
  receipt=self.exe.parent/'.avs-receipt.json';record=json.loads(receipt.read_text());record['files'][self.exe.name]=L['digest'](self.exe);receipt.write_text(json.dumps(record))
  N['execute534'](self.ai,self.rid,self.assets,self.job,self.beat,self.backend,self.stop,1)
  text,r=N['result534'](J,self.job,self.m,'cuda',1);self.assertEqual(text,'fixture text');self.assertEqual(json.loads(r)['device'],'CUDA1');self.assert_dead()
  self.assertRaises(ValueError,N['result534'],J,self.job,self.m,'cuda',0)
 def test_unsupported_and_cpu(self):
  for rid,b in [('linux-arm64','cuda'),('win-x64','cpu'),('osx-x64','metal'),('win-x64','metal')]:
   with self.assertRaises(ValueError):N['profile534'](self.ai,rid,self.assets,b)
 def test_runtime_tamper(self):
  self.exe.write_text('tampered');self.assertRaises(RuntimeError,self.execute);self.assertFalse(self.marker.exists())
 def test_model_tamper(self):
  self.model.write_bytes(b'changed');self.assertRaises(RuntimeError,self.execute);self.assertFalse(self.marker.exists())
 def test_model_changes_during_inference(self):
  self.request('mutate');self.assertRaises(RuntimeError,self.execute);self.assertFalse((self.job/'result.json').exists());self.assert_dead()
 def test_incomplete_result(self):
  self.request('incomplete');self.assertRaises(RuntimeError,self.execute);self.assertFalse((self.job/'result.json').exists());self.assert_dead()
 def test_lock_contention(self):
  lock=runpy.run_path(str(BRIDGE/'comfy_diffusion533.py'))['setup_lock533']
  with lock(self.models):self.assertRaises(RuntimeError,self.execute)
  self.assertFalse(self.marker.exists())
 def test_stop(self):
  self.request('wait')
  def cancel():
   deadline=time.monotonic()+8
   while not self.marker.exists() and time.monotonic()<deadline:time.sleep(.05)
   (self.home/'avs-native-stop532').touch()
  t=threading.Thread(target=cancel);t.start()
  try:self.assertRaises(RuntimeError,self.execute)
  finally:t.join()
  self.assert_dead();self.assertFalse((self.job/'result.json').exists())
 def test_pipe_eof(self):
  self.request('wait');p=subprocess.Popen([sys.executable,'-I','-S','-B',str(self.assets/'comfy_llama534.py'),str(self.ai),self.rid,str(self.assets),str(self.job),str(self.beat),self.backend],stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,start_new_session=True)
  try:
   deadline=time.monotonic()+8
   while not self.marker.exists() and time.monotonic()<deadline:time.sleep(.05)
   self.assertTrue(self.marker.exists());p.stdin.close();self.assertNotEqual(p.wait(timeout=15),0);self.assert_dead();self.assertFalse((self.job/'result.json').exists())
  finally:
   if p.poll() is None:os.killpg(p.pid,9);p.wait()
 def test_no_overwrite(self):
  p=self.job/'result.json';p.write_text('old');self.assertRaises(RuntimeError,self.execute);self.assertEqual(p.read_text(),'old');self.assertFalse(self.marker.exists())
 def test_install_mapping(self):
  for rid in ('win-x64','osx-arm64','linux-x64','linux-arm64'):
   runtime=self.home/rid;name=W['install532'](runtime,self.ai,rid,self.assets,self.beat);p=runtime/'custom_nodes'/name/'__init__.py';spec=importlib.util.spec_from_file_location('native534',p,submodule_search_locations=[str(p.parent)]);mod=importlib.util.module_from_spec(spec)
   with patch.dict(sys.modules,{'native534':mod}):
    for k in list(sys.modules):
     if k.startswith('native534.'):sys.modules.pop(k)
    spec.loader.exec_module(mod);self.assertIn('AVSNativeLlm534',mod.NODE_CLASS_MAPPINGS);self.assertIn('AVSNativeDiffusion533',mod.NODE_CLASS_MAPPINGS)
if __name__=='__main__':unittest.main(verbosity=2)
