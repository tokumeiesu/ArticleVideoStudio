"""Worker route admission, legacy estimate and model recovery; no Windows GPU."""
import hashlib,io,json,os,pathlib,runpy,tempfile,threading,unittest,urllib.error
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
J=runpy.run_path(str(ROOT/'Flutter/assets/environment/llama_job.py'));G=J['run'].__globals__;L=J['L'];LG=L['reserved_cuda'].__globals__;M=L['MIB'];GIB=1024*M
class Stop(threading.Event):
 def wait(self,seconds):return self.is_set()
class Response(io.BytesIO):
 def __init__(self,data,status,headers):super().__init__(data);self.status=status;self.headers=headers
class LlmAdmission(unittest.TestCase):
 def setUp(self):
  tmp=tempfile.TemporaryDirectory();self.addCleanup(tmp.cleanup);self.root=pathlib.Path(tmp.name);self.models=self.root/'models';self.models.mkdir();self.job=self.root/'job';self.job.mkdir();self.stop=Stop();self.payload=b'GGUF'+b'x'*4096;repo,file=J['CANDIDATES'][0];self.m=dict(repo=repo,file=file,revision='a'*40,sha=hashlib.sha256(self.payload).hexdigest(),size=len(self.payload),license='apache-2.0');self.path=J['path_for'](self.models,self.m);self.part=self.path.with_suffix('.gguf.part');(self.root/'llm-model.json').write_text(json.dumps(self.m))
 def fake_route(self,devices):return patch.dict(LG,{'gpu_verify':lambda *a:'exe','gpu_probe':lambda *a:devices})
 def test_estimate_from_avalonia(self):
  old=(ROOT.parent/'Source/Common/StudioAutoAcceleratorR141ifix14f.cs').read_text();self.assertIn('Math.Max(0,context-4096)*256L*1024',old);self.assertIn('DraftBytes(bytes,c)+512L*1048576',old)
  self.assertEqual(L['gpu_need'](512*M,16384)+512*M,5632*M)
  for size in (4,512*M,2*GIB):
   need=L['gpu_need'](size,16384)+512*M
   for free in (2*GIB,6*GIB,8*GIB,12*GIB):
    with self.fake_route([('CUDA0','fixture',free)]):
     self.assertEqual(L['reserved_cuda'](self.root,size,16384)[2],'CUDA0')
 def test_wrong_device_and_visibility_refused(self):
  for devices in ([],[('CUDA1','fixture',12*GIB)],[('CUDA0','a',12*GIB),('CUDA1','b',12*GIB)]):
   with self.fake_route(devices),self.assertRaises(ValueError):L['reserved_cuda'](self.root,512*M,16384)
  with self.fake_route([('CUDA0','a',12*GIB)]),patch.dict(os.environ,{'CUDA_VISIBLE_DEVICES':'0'}),self.assertRaisesRegex(ValueError,'visibility'):L['reserved_cuda'](self.root,512*M,16384)
 def test_route_record_mismatch_before_gpu_probe(self):
  self.path.write_bytes(self.payload)
  for record in (None,{'size':len(self.payload)+1,'route':'generate-cuda'},{'size':len(self.payload),'route':'generate-vulkan'}):
   if record is not None:(self.job/'admission.json').write_text(json.dumps(record))
   with patch.dict(G,{'runtime':lambda *a:'cpu'}),patch.dict(L,{'reserved_cuda':lambda *a:self.fail('GPU probe before admission')}),self.assertRaises(ValueError):J['run'](self.root,'win-x64',self.models,self.job,'generate-cuda',self.stop)
 def test_plain_generate_never_selects_gpu(self):
  self.path.write_bytes(self.payload);(self.job/'request.json').write_text('{}');calls=[]
  def generate(*a,**kw):calls.append(kw['device']);return {'choices':[]}
  with patch.dict(G,{'runtime':lambda *a:'cpu','generate':generate}),patch.dict(L,{'choose_gpu':lambda *a:self.fail('unreserved GPU')}):J['run'](self.root,'win-x64',self.models,self.job,'generate',self.stop)
  self.assertEqual(calls,[None]);self.assertTrue((self.job/'result.json').exists())
 def test_vulkan_only_selection(self):
  self.path.write_bytes(self.payload);(self.job/'request.json').write_text('{}');(self.job/'admission.json').write_text(json.dumps({'size':len(self.payload),'route':'generate-vulkan'}));calls=[]
  def choose(root,size,ctx,backends):self.assertEqual(backends,('vulkan',));calls.append(backends);return None
  with patch.dict(G,{'runtime':lambda *a:'cpu','generate':lambda *a,**kw:self.fail('CPU fallback')}),patch.dict(L,{'choose_gpu':choose}),self.assertRaisesRegex(ValueError,'no CPU retry'):J['run'](self.root,'win-x64',self.models,self.job,'generate-vulkan',self.stop)
  self.assertEqual(calls,[('vulkan',)]);self.assertFalse((self.job/'result.json').exists())
 def test_repair_uses_verified_partial_preserves_old(self):
  self.path.write_bytes(b'broken');self.part.write_bytes(self.payload)
  with patch('urllib.request.build_opener',side_effect=AssertionError('offline')):self.assertEqual(J['fetch_model'](self.models,self.m,self.stop),self.path)
  self.assertEqual(self.path.read_bytes(),self.payload);self.assertEqual(next(self.models.glob('*.corrupt-*')).read_bytes(),b'broken');self.assertFalse(self.part.exists())
 def test_repair_failure_keeps_previous_and_rejects_link(self):
  self.path.write_bytes(b'broken');self.part.write_bytes(b'x'*len(self.payload))
  with self.assertRaisesRegex(ValueError,'SHA-256'):J['fetch_model'](self.models,self.m,self.stop)
  self.assertEqual(self.path.read_bytes(),b'broken');self.assertFalse(list(self.models.glob('*.corrupt-*')));self.path.unlink();other=self.root/'other';other.write_bytes(b'untouched');self.path.symlink_to(other)
  with self.assertRaises(ValueError):J['fetch_model'](self.models,self.m,self.stop)
  self.assertEqual(other.read_bytes(),b'untouched')
 def test_retry_resumes_bytes_and_caps_attempts(self):
  self.part.write_bytes(self.payload[:100]);calls=[];payload=self.payload
  class Opener:
   def open(_,req,timeout):
    calls.append(req.get_header('Range'));offset=int(calls[-1].split('=')[1].split('-')[0]);self.assertEqual(offset,100)
    if len(calls)<3:raise urllib.error.HTTPError(req.full_url,503,'test',{},None)
    return Response(payload[offset:],206,{'Content-Range':f'bytes {offset}-{len(payload)-1}/{len(payload)}','Content-Length':str(len(payload)-offset)})
  with patch('urllib.request.build_opener',return_value=Opener()):J['fetch_model'](self.models,self.m,self.stop)
  self.assertEqual(calls,['bytes=100-']*3);self.assertEqual(self.path.read_bytes(),payload)
 def test_retry_no_integrity_retry_and_cancel(self):
  self.assertFalse(J['transient_download'](urllib.error.HTTPError('https://test',403,'test',{},None)));self.assertFalse(J['transient_download'](ValueError('hash')));self.assertTrue(J['transient_download'](urllib.error.HTTPError('https://test',429,'test',{},None)))
  calls=[]
  def fail(*a):calls.append(1);self.stop.set();raise TimeoutError('transient')
  with patch.dict(G,{'_fetch_model_once':fail}),self.assertRaisesRegex(RuntimeError,'cancelled'):J['fetch_model'](self.models,self.m,self.stop)
  self.assertEqual(calls,[1])
 def test_replacement_rename_failure_restores_old(self):
  self.path.write_bytes(b'broken');self.part.write_bytes(self.payload);original=pathlib.Path.replace
  def replace(src,dst):
   if src==self.part:raise PermissionError('locked target')
   return original(src,dst)
  with patch.object(pathlib.Path,'replace',replace),self.assertRaises(PermissionError):J['fetch_model'](self.models,self.m,self.stop)
  self.assertEqual(self.path.read_bytes(),b'broken');self.assertEqual(self.part.read_bytes(),self.payload);self.assertFalse(list(self.models.glob('*.corrupt-*')))
 def test_retry_exhaustion_keeps_partial(self):
  self.part.write_bytes(self.payload[:100]);calls=[]
  class Opener:
   def open(_,req,timeout):calls.append(req.get_header('Range'));raise urllib.error.HTTPError(req.full_url,429,'test',{},None)
  with patch('urllib.request.build_opener',return_value=Opener()),self.assertRaises(urllib.error.HTTPError):J['fetch_model'](self.models,self.m,self.stop)
  self.assertEqual(calls,['bytes=100-']*3);self.assertEqual(self.part.read_bytes(),self.payload[:100]);self.assertFalse(self.path.exists())
 def test_source_wiring(self):
  lib=ROOT/'Flutter/lib';mem=(lib/'inference_memory.dart').read_text();llm=(lib/'environment_llama_model.dart').read_text();sd=(lib/'environment_diffusion.dart').read_text()
  self.assertIn("devicePool:'nvidia-single-0'",mem);self.assertIn("devicePool:'nvidia-single-0'",sd);self.assertIn('runWindowsLlama',llm);self.assertIn('admission.json',llm);self.assertIn("runExclusiveSetup('Vulkan画像生成",sd);self.assertIn("runExclusiveSetup('LLM GPU環境検査",llm)
  for backend in ('cuda','vulkan'):self.assertIn(L['GPU_ASSETS'][backend][0][1],llm)
if __name__=='__main__':unittest.main(verbosity=2)
