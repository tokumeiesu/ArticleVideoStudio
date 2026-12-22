"""Offline tar acquisition, real loopback fixture execution, Linux CUDA config.
No real GPU, NVIDIA toolkit, upstream download or official ComfyUI execution.
"""
import hashlib,io,json,os,runpy,sys,tarfile,tempfile,threading,unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1]
A=ROOT/'Flutter/assets/environment'
J=runpy.run_path(str(A/'llama_job.py'));L=J['L'];LG=L['gpu_target'].__globals__;JG=J['run'].__globals__
D=runpy.run_path(str(A/'diffusion_job.py'));DG=D['install'].__globals__
SERVER=runpy.run_path(str(ROOT/'Tests/comfy_native_llama534.py'))['SERVER']
@unittest.skipUnless(sys.platform=='linux','Linux fixture')
class LinuxGPU(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.base=Path(self.tmp.name);self.root=self.base/'linux-x64';self.root.mkdir();self.models=self.base/'models';self.models.mkdir();self.job=self.base/'job';self.job.mkdir();self.stop=threading.Event()
  raw=b'GGUF'+b'x'*40;sha=hashlib.sha256(raw).hexdigest();self.m={'source':'local','file':'fixture.gguf','sha':sha,'size':len(raw)};self.model=self.models/(sha+'.gguf');self.model.write_bytes(raw);(self.root/'llm-model.json').write_text(json.dumps(self.m));self.selection=self.root/'active-backend535.json';self.body={'messages':[{'role':'system','content':'system'},{'role':'user','content':'hello'}],'max_tokens':32};(self.job/'request.json').write_text(json.dumps(self.body))
 def tar(self,name,files):
  p=self.base/name
  with tarfile.open(p,'w:gz') as t:
   for path,raw in files.items():
    e=tarfile.TarInfo(path);e.mode=0o755;e.size=len(raw);t.addfile(e,io.BytesIO(raw))
  return name,L['digest'](p)
 def fixtures(self):
  pins={}
  for b in ('cuda','vulkan'):
   archive=self.tar(b+'.tar.gz',{'engine/llama-server':('#!'+sys.executable+'\n'+SERVER).encode()});pins[b]=(archive,)
  pins['cuda']+=(self.tar('cudart.tar.gz',{'dependency/libcudart.so.12':b'fixture'}),)
  for b,rows in pins.items():
   cache=self.root/'accelerators'/b/'archives';cache.mkdir(parents=True)
   for n,h in rows:(cache/(h+'.tar.gz')).write_bytes((self.base/n).read_bytes())
  return pins
 def test_install_switch_and_generation(self):
  pins=self.fixtures()
  with patch.dict(LG,{'LINUX_GPU_ASSETS':{'linux-x64':pins}}),patch.dict(L,{'LINUX_GPU_ASSETS':{'linux-x64':pins}}),patch('urllib.request.build_opener',wraps=__import__('urllib.request',fromlist=['build_opener']).build_opener):
   for b in ('cuda','vulkan'):
    J['run'](self.root,'linux-x64',self.models,self.job,'accelerator-'+b,self.stop);self.assertEqual(json.loads(self.selection.read_text()),{'backend':b});J['run'](self.root,'linux-x64',self.models,self.job,'generate',self.stop);self.assertEqual(json.loads((self.job/'result.json').read_text())['choices'][0]['message']['content'],'fixture text');(self.job/'result.json').unlink();pid=int((self.models/'server.pid').read_text());self.assertRaises(ProcessLookupError,os.kill,pid,0)
   exe=L['gpu_verify'](self.root,'cuda');self.assertIn(str(exe.parent.parent/'dependency'),L['runtime_env'](exe)['LD_LIBRARY_PATH'].split(os.pathsep))
   exe=L['gpu_verify'](self.root,'vulkan');exe.write_text('corrupt');self.assertRaises(ValueError,J['run'],self.root,'linux-x64',self.models,self.job,'generate',self.stop);self.assertFalse((self.job/'result.json').exists());self.assertEqual(json.loads(self.selection.read_text()),{'backend':'vulkan'})
   J['run'](self.root,'linux-x64',self.models,self.job,'accelerator-vulkan',self.stop);self.assertTrue(L['gpu_verify'](self.root,'vulkan').is_file());self.assertEqual(next(exe.parent.parent.parent.glob('.gpu-recovery-*/runtime/engine/llama-server')).read_text(),'corrupt')
 def test_failed_probe_retains_selection(self):
  self.selection.write_text('{"backend":"vulkan"}');old=self.selection.read_bytes()
  with patch.dict(L,{'install_gpu':lambda *a:None}),patch.dict(JG,{'linux_route535':lambda *a:(self.base/'fake','CUDA0'),'generate':lambda *a,**k:(_ for _ in ()).throw(RuntimeError('probe failed'))}):
   self.assertRaises(RuntimeError,J['run'],self.root,'linux-x64',self.models,self.job,'accelerator-cuda',self.stop)
  self.assertEqual(self.selection.read_bytes(),old)
 def test_invalid_selection_and_arm_cuda_rejected(self):
  self.selection.write_text('{"backend":"metal"}');self.assertRaises(ValueError,J['linux_backend535'],self.root,'linux-x64');self.selection.unlink();self.assertEqual(J['linux_backend535'](self.root,'linux-x64'),'cpu');self.assertRaises(KeyError,L['gpu_assets'],self.base/'linux-arm64','cuda')
 def test_linux_cuda_config(self):
  self.assertEqual(D['profile_revision']('linux-x64','cuda'),D['LINUX_CUDA_REVISION']);self.assertRaises(ValueError,D['profile_revision'],'linux-arm64','cuda');sdk=self.base/'cuda';nvcc=sdk/'bin/nvcc';nvcc.parent.mkdir(parents=True);nvcc.touch();(sdk/'include').mkdir();(sdk/'include/cuda.h').touch();self.assertEqual(D['linux_cuda_sdk'](str(nvcc)),(sdk,nvcc));args=D['configure_args']('cmake','src','build','linux-x64','cuda','/usr/bin/cc','/usr/bin/c++',cuda_sdk=sdk,cuda_arch=89);self.assertIn('-DAVS_DIFFUSION_CUDA=ON',args);self.assertIn('-DCMAKE_CUDA_ARCHITECTURES=89',args);self.assertNotIn('-T',args)
 def test_linux_cuda_install_isolated_publication(self):
  sdk=self.base/'sdk';nvcc=sdk/'bin/nvcc';events=[];root=self.base/'diffusion';target=root/D['LINUX_CUDA_REVISION']
  def run(args,stop,timeout,env=None,capture=False):
   if 'rev-parse' in args:return D['COMMIT']
   if '--version' in args:return 'release 12.8, fixture'
   if '--list-gpu-arch' in args:return 'compute_89'
   if '--build' in args:
    b=Path(args[args.index('--build')+1]);b.mkdir();(b/'libavs_diffusion.so').write_bytes(b'fixture')
   if '--probe' in args:self.assertFalse(target.exists());events.append('probe');self.assertEqual(args[-1],'cuda')
   return ''
  with patch.dict(DG,{'run':run,'linux_cuda_sdk':lambda *a:(sdk,nvcc),'cuda_architectures':lambda:(89,)}),patch.dict(DG['M'],{'build_tool':lambda n:n}):
   D['install'](root,'linux-x64',self.stop,'cuda');lib=D['runtime'](root,'linux-x64','cuda');D['check_cuda_arch'](lib,89);self.assertEqual(events,['probe']);self.assertEqual(lib.read_bytes(),b'fixture')
if __name__=='__main__':unittest.main(verbosity=2)
