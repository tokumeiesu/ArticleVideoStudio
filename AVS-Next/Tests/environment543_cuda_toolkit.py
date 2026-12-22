"""Actual fixture executable + SDK root admission; source checks for Dart setup routing.
No NVIDIA hardware, real Toolkit or privileged package installation is used.
"""
import os,pathlib,runpy,subprocess,tempfile,unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]; E=ROOT/'Flutter/assets/environment'
R=runpy.run_path(str(E/'runtime_install.py'))
class Toolkit(unittest.TestCase):
 def setUp(self):
  self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup);self.root=pathlib.Path(self.temp.name)
 def fixture(self,version='12.8'):
  sdk=self.root/('cuda-'+version);nvcc=sdk/'bin/nvcc';nvcc.parent.mkdir(parents=True);(sdk/'include').mkdir()
  for h in ('cuda.h','cuda_runtime.h','cublas_v2.h'):(sdk/'include'/h).touch()
  nvcc.write_text('#!/bin/sh\nprintf "Cuda compilation tools, release '+version+', V'+version+'.1\\n"\n');nvcc.chmod(0o700);return sdk,nvcc
 @staticmethod
 def probe(p):return subprocess.check_output([str(p),'--version'],text=True,timeout=5)
 @unittest.skipIf(os.name=='nt','POSIX nvcc fixture')
 def test_canonical_sdk_link(self):
  sdk,nvcc=self.fixture();alias=self.root/'cuda';alias.symlink_to(sdk,target_is_directory=True)
  self.assertEqual(R['linux_cuda_toolkit543'](alias/'bin/nvcc',self.probe),(sdk,nvcc))
 @unittest.skipIf(os.name=='nt','POSIX nvcc fixture')
 def test_versions_and_missing_headers(self):
  for v in ('12.9','13.0','12.7'):
   sdk,nvcc=self.fixture(v)
   if v=='12.9':self.assertEqual(R['linux_cuda_toolkit543'](nvcc,self.probe),(sdk,nvcc));(sdk/'include/cublas_v2.h').unlink()
   with self.assertRaises(ValueError):R['linux_cuda_toolkit543'](nvcc,self.probe)
 @unittest.skipIf(os.name=='nt','POSIX nvcc fixture')
 def test_non_executable_and_relative(self):
  sdk,nvcc=self.fixture();nvcc.chmod(0o600)
  for p in (nvcc,pathlib.Path('bin/nvcc')):
   with self.assertRaises(ValueError):R['linux_cuda_toolkit543'](p,self.probe)
 def test_package_route_is_driver_free_intent(self):
  linux=(ROOT/'Adapters/Linux/native_library.dart').read_text();start=linux.index('Future<List<String>?> environmentCudaToolkitInstallCommand');end=linux.index('List<List<String>> environmentBuildInstallCommands',start);s=linux[start:end]
  for v in ('cuda-toolkit-12-8','cuda-toolkit-12-9','--no-install-recommends','--no-remove','APT::Get::AllowUnauthenticated=false',"['-s',...args]",'Remv ','cuda-drivers','/usr/bin/pkexec','Candidate:'):self.assertIn(v,s)
  for v in ('add-apt-repository','apt-key','--allow-unauthenticated','curl','sudo'):self.assertNotIn(v,s)
  for target in ('Windows','Android','iOS','macOS'):self.assertIn('environmentCudaToolkitInstallCommand() async=>null',(ROOT/'Adapters'/target/'native_library.dart').read_text())
 def test_common_toolchain_routing(self):
  s=(ROOT/'Flutter/lib/environment_build_tools.dart').read_text();self.assertIn('environmentCudaToolkitInstallCommand()',s);self.assertIn('if(approved!=true||!context.mounted)return null;',s);self.assertIn('verifyLinuxCudaToolkit543(candidate',s);self.assertIn("'-lcublas'",s);self.assertIn('timeout:null',s);self.assertIn('excluded.add(candidate)',s)
  for name in ('llama_desktop538.py','whisper_desktop531.py'):self.assertIn("M['linux_cuda_toolkit543']",(E/name).read_text())
  self.assertNotIn('対応する公式Toolkitを導入後に再試行',(ROOT/'Flutter/lib/environment_whisper.dart').read_text())
 def test_multi_gpu_presence_separate_from_memory(self):
  self.assertIn('environmentCudaDevicePresent543()', (ROOT/'Flutter/lib/environment_setup.dart').read_text())
  for target in ('Linux','Windows'):
   s=(ROOT/'Adapters'/target/'native_library.dart').read_text();self.assertIn('_cudaProbe543(anyDevice:true)',s);self.assertIn('if(anyDevice)',s)
if __name__=='__main__':unittest.main(verbosity=2)
