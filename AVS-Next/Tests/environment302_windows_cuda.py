"""Host ABI fixture and Windows CUDA preflight/publication tests. No NVIDIA hardware execution."""
import ctypes,json,os,pathlib,runpy,subprocess,tempfile,threading,unittest
from types import SimpleNamespace
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
A=ROOT/'Flutter/assets/environment';D=runpy.run_path(str(A/'diffusion_job.py'));G=D['install'].__globals__;M=G['M']
PE=runpy.run_path(str(ROOT/'Tests/environment287_windows_diffusion.py'))['pe']
HEADER=runpy.run_path(str(ROOT/'Tests/environment265_reference.py'))['HEADER']
class CUDA(unittest.TestCase):
 def setUp(self):
  tmp=tempfile.TemporaryDirectory();self.addCleanup(tmp.cleanup);self.r=pathlib.Path(tmp.name);self.stop=threading.Event();self.sdk=self.r/'SDK with spaces'/'v12.8';self.nvcc=self.sdk/'bin/nvcc.exe'
  for p in (self.nvcc,self.sdk/'include/cuda.h',self.sdk/'lib/x64/cudart.lib',self.sdk/'lib/x64/cublas.lib',*(self.sdk/'bin'/x for x in D['CUDA_DLLS'])):
   p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(PE())
 def test_profile_and_configuration(self):
  self.assertEqual(D['profile_revision']('win-x64','cuda'),D['WINDOWS_CUDA_REVISION']);self.assertEqual(len({D['profile_revision']('win-x64',b) for b in ('cpu','vulkan','cuda')}),3)
  for rid in ('linux-arm64','osx-arm64','android-arm64','win-arm64'):
   with self.assertRaises(ValueError):D['profile_revision'](rid,'cuda')
  args=D['configure_args']('cmake','src','build','win-x64','cuda',zlib=self.r/'zlib',cuda_sdk=self.sdk,cuda_arch=89)
  for v in ('-T','cuda='+str(self.sdk),'-DCUDAToolkit_ROOT='+str(self.sdk),'-DCMAKE_CUDA_ARCHITECTURES=89','-DAVS_DIFFUSION_CUDA=ON','-DAVS_DIFFUSION_VULKAN=OFF','-DAVS_DIFFUSION_METAL=OFF'):self.assertIn(v,args)
  with self.assertRaises(ValueError):D['configure_args']('cmake','src','build','win-x64','cuda',zlib=self.r/'zlib')
 def test_sdk(self):
  self.assertEqual(D['windows_cuda_sdk'](str(self.nvcc)),self.sdk)
  for p in (self.nvcc,self.sdk/'include/cuda.h',self.sdk/'lib/x64/cublas.lib',*(self.sdk/'bin'/x for x in D['CUDA_DLLS'])):
   p.unlink()
   with self.assertRaises(ValueError):D['windows_cuda_sdk'](str(self.nvcc))
   p.write_bytes(PE())
  with self.assertRaises(ValueError):D['windows_cuda_sdk']('nvcc.exe')
 def test_vram_guard(self):
  gib=1024**3;self.assertEqual(D['cuda_guard'](2*gib,(89,5*gib,8*gib)),89)
  for sample in ((89,4*gib,8*gib),(89,0,8*gib)):
   self.assertEqual(D['cuda_guard'](2*gib,sample),89)
  with self.assertRaises(ValueError):D['cuda_guard'](2*gib,(89,9*gib,8*gib))
  self.assertEqual(D['cuda_guard'](6*gib,(89,8*gib,8*gib)),89)
 def test_no_fallback(self):
  class Native:
   def __init__(self,v):self.v=v
   def avs_diffusion_e11_backend(self,policy,out,n):out.value=self.v;return 0
  self.assertEqual(D['select_backend'](Native(b'CUDA0'),'cuda'),b'CUDA0')
  for v in (b'cpu',b'CUDA1',b'Vulkan0',b'Metal0',b'CUDA',b'CUDA-0'):
   with self.assertRaises(ValueError):D['select_backend'](Native(v),'cuda')
 def test_arch_receipt(self):
  lib=self.r/'avs_diffusion.dll';lib.touch();rec=self.r/'cuda-arch.json';rec.write_text('{"architectures":[89]}');D['check_cuda_arch'](lib,89)
  with self.assertRaises(ValueError):D['check_cuda_arch'](lib,120)
 def test_native_explicit_cuda_and_cpu_preserved(self):
  header=HEADER.replace('Vulkan0\\tfixture\\nMetal0\\tfixture\\n','Vulkan0\\tfixture\\nMetal0\\tfixture\\nCUDA1\\tfixture\\nCUDA0\\tfixture\\n').replace('return p->model_path&&*p->model_path?new sd_ctx_t():nullptr;', 'return p->model_path&&*p->model_path&&!strcmp(p->backend,"CUDA0")&&!strcmp(p->params_backend,"CUDA0")&&!p->auto_fit?new sd_ctx_t():nullptr;')
  (self.r/'stable-diffusion.h').write_text(header);src=A/'diffusion';model=self.r/'model.safetensors';model.write_bytes(b'fixture'*4)
  for enabled in (False,True):
   lib=self.r/('cuda.so' if enabled else 'cpu.so');args=['g++','-std=c++17','-shared','-fPIC','-pthread','-I'+str(self.r),str(src/'AvsDiffusionE11.cpp'),str(src/'AvsMediaE11.cpp'),'-lz','-o',str(lib)]
   if enabled:args.insert(1,'-DAVS_DIFFUSION_CUDA302=1')
   subprocess.run(args,check=True,timeout=60);native=ctypes.CDLL(str(lib));out=ctypes.create_string_buffer(64);rc=native.avs_diffusion_e11_backend(b'cuda',out,len(out));self.assertEqual(rc,0 if enabled else -1)
   if enabled:
    self.assertEqual(out.value,b'CUDA0');(self.r/'cuda-arch.json').write_text('{"architectures":[89]}')
    with patch.dict(G,{'load':lambda *a:native,'available_memory':lambda:32*1024**3,'cuda_sample':lambda *args:(89,8*1024**3,8*1024**3),'cuda_architectures':lambda:(89,)}):
     png=self.r/'out.png';D['generate'](lib,model,dict(prompt='sample',negative='',width=256,height=256,steps=1,seed=42),png,self.stop,'cuda');D['png_check'](png,256,256)
   self.assertEqual(native.avs_diffusion_e11_backend(b'cpu',out,len(out)),0);self.assertEqual(out.value,b'cpu')
 def test_install_and_receipt(self):
  for scenario in ('ok','probe-fail','bad-arch','cancel'):
   root=self.r/scenario;cpu=root/D['WINDOWS_REVISION'];cpu.mkdir(parents=True);(cpu/'keep').write_bytes(b'cpu');target=root/D['WINDOWS_CUDA_REVISION'];events=[];self.stop.clear()
   def run(args,stop,timeout,env=None,capture=False):
    if '--version' in args:return 'Cuda compilation tools, release 12.8, V12.8.93'
    if '--list-gpu-arch' in args:return 'compute_75\ncompute_89' if scenario!='bad-arch' else 'compute_75'
    if 'rev-parse' in args:return D['COMMIT']
    if 'status' in args:return ''
    if args[0]=='cmake' and '-S' in args:
     self.assertIn('-DCMAKE_CUDA_ARCHITECTURES=89',args);self.assertEqual(env['CUDA_PATH'],str(self.sdk));events.append('configure')
    if '--build' in args:
     build=pathlib.Path(args[args.index('--build')+1]);build.mkdir();(build/'avs_diffusion.dll').write_bytes(PE());events.append('build')
    if '--probe' in args:
     self.assertFalse(target.exists());self.assertEqual(args[-1],'cuda');self.assertTrue(all((args[-2].parent/n).exists() for n in D['CUDA_DLLS']));events.append('probe')
     if scenario=='probe-fail':raise RuntimeError('device unavailable')
     if scenario=='cancel':stop.set()
    return ''
   with patch.dict(M,{'build_tool':lambda n:str(self.nvcc) if n=='nvcc' else n}),patch.dict(G,{'run':run,'windows_zlib':lambda root,work,stop:work/'zlib','cuda_sample':lambda *args:(89,8*1024**3,8*1024**3),'cuda_architectures':lambda:(89,)}):
    if scenario=='ok':
     D['install'](root,'win-x64',self.stop,'cuda');lib=D['runtime'](root,'win-x64','cuda');D['check_cuda_arch'](lib,89);(lib.parent/D['CUDA_DLLS'][0]).write_bytes(b'corrupt')
     with self.assertRaises(ValueError):D['runtime'](root,'win-x64','cuda')
    else:
     with self.assertRaises((RuntimeError,ValueError)):D['install'](root,'win-x64',self.stop,'cuda')
     self.assertFalse(target.exists())
   self.assertEqual(events,[] if scenario=='bad-arch' else ['configure','build','probe']);self.assertEqual((cpu/'keep').read_bytes(),b'cpu')
 def test_repair(self):
  for scenario in ('ok','probe-fail','cancel','rename-fail'):
   root=self.r/('repair-'+scenario);target=root/D['WINDOWS_CUDA_REVISION'];target.mkdir(parents=True);(target/'corrupt').write_bytes(b'old');selection=root/'python.json';selection.write_text('old selection');(root/'model.json').write_text('model data');self.stop.clear()
   def run(args,stop,timeout,env=None,capture=False):
    if '--version' in args:return 'release 12.8,'
    if '--list-gpu-arch' in args:return 'compute_89'
    if 'rev-parse' in args:return D['COMMIT']
    if '--build' in args:
     build=pathlib.Path(args[args.index('--build')+1]);build.mkdir();(build/'avs_diffusion.dll').write_bytes(PE())
    if '--probe' in args:
     self.assertEqual((target/'corrupt').read_bytes(),b'old');self.assertEqual(selection.read_text(),'old selection')
     if scenario=='probe-fail':raise RuntimeError('failed')
     if scenario=='cancel':stop.set()
    return ''
   rename=pathlib.Path.rename
   def ren(path,dest):
    if scenario=='rename-fail' and path.name=='verified':raise OSError('fixture failure')
    return rename(path,dest)
   with patch.dict(M,{'build_tool':lambda n:str(self.nvcc) if n=='nvcc' else n}),patch.dict(G,{'run':run,'windows_zlib':lambda root,work,stop:work/'zlib','cuda_sample':lambda *args:(89,8*1024**3,8*1024**3),'cuda_architectures':lambda:(89,)}),patch.object(pathlib.Path,'rename',ren):
    if scenario=='ok':
     D['install'](root,'win-x64',self.stop,'cuda',repair=True);self.assertEqual(D['runtime'](root,'win-x64','cuda').read_bytes(),PE());self.assertFalse(selection.exists());backup=next(root.glob('.cuda-repair-backup-*'));self.assertEqual((backup/'runtime/corrupt').read_bytes(),b'old');self.assertEqual((backup/'python.json').read_text(),'old selection')
    else:
     with self.assertRaises((RuntimeError,OSError)):D['install'](root,'win-x64',self.stop,'cuda',repair=True)
     self.assertEqual((target/'corrupt').read_bytes(),b'old');self.assertEqual(selection.read_text(),'old selection')
   self.assertEqual((root/'model.json').read_text(),'model data')
 def test_wiring(self):
  gui=(ROOT/'Flutter/lib/environment_diffusion.dart').read_text();settings=(ROOT/'Flutter/lib/environment_setup.dart').read_text();adapter=(ROOT/'Adapters/Windows/native_library.dart').read_text();cmake=(A/'diffusion/CMakeLists.txt').read_text()
  self.assertIn(D['WINDOWS_CUDA_REVISION'],gui);self.assertIn('await _select(backend,runner.check)',gui);self.assertIn("requestedBackend:'cuda'",settings);self.assertIn("'Nvidia.CUDA'",adapter);self.assertIn("'--interactive'",adapter);self.assertIn('NOT TARGET ggml-cuda',cmake)
  self.assertEqual((A/'diffusion/AvsBackendE11d.h').read_bytes(),(ROOT.parent/'Source/Common/NativeGeneration383/AvsBackendE11d.h').read_bytes())
if __name__=='__main__':unittest.main(verbosity=2)
