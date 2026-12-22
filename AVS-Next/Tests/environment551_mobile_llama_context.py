"""Compile the mobile C++ file ABI with a controlled llama/GPU API fixture."""
import ctypes as C, os, pathlib, subprocess, tempfile, unittest
from unittest.mock import patch
from environment529_mobile_gpu_llama import GPU_HEADER, GPU_EXTRA, ROOT
HEADER=GPU_HEADER.replace('#pragma once','#pragma once\n#include <cstdlib>').replace('p.n_ctx!=4096','p.n_ctx!=std::atoi(std::getenv("AVS_TEST_CONTEXT"))').replace('return t>=3;', 'return t>=std::atoi(std::getenv("AVS_TEST_EOG"));').replace('const char* s=t==1?', 'p[0]=97;return 1;const char* s=t==1?')
class MobileContext(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);cls.root=pathlib.Path(cls.tmp.name);(cls.root/'llama.h').write_text(HEADER);(cls.root/'fixture.cpp').write_text(GPU_EXTRA);cls.libs={}
  for backend in ('vulkan','metal'):
   lib=cls.root/(backend+'.so');subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_LLAMA_GPU529="'+backend+'"','-I'+str(cls.root),str(ROOT/'Core/native_llama/AvsAiE10.cpp'),str(ROOT/'Core/native_llama/AvsLlamaJob274.cpp'),str(cls.root/'fixture.cpp'),'-o',str(lib)],check=True,timeout=45)
   d=C.CDLL(str(lib));d.avs_llama_context551.argtypes=[C.c_char_p]*5+[C.c_int]*2;d.avs_llama_context551.restype=C.c_int;d.avs_llama_gpu529.argtypes=[C.c_char_p]*5+[C.c_int];d.avs_llama_gpu529.restype=C.c_int;cls.libs[backend]=d
 def setUp(self):
  t=tempfile.TemporaryDirectory(dir=self.root);self.addCleanup(t.cleanup);self.d=pathlib.Path(t.name);self.model=self.d/'m.gguf';self.model.write_bytes(b'GGUF'+bytes(60));self.out=self.d/'out';self.cancel=self.d/'cancel'
  for d in self.libs.values():d.mode529(1,1);d.test_truncate(0)
 def invoke(self,d,n,limit,tier,eog=3,gpu=1,legacy=False):
  args=(os.fsencode(self.model),b'system instruction',b'a'*n,os.fsencode(self.out),os.fsencode(self.cancel),limit)
  with patch.dict(os.environ,{'AVS_TEST_CONTEXT':str(tier),'AVS_TEST_EOG':str(eog)}):
   rc=d.avs_llama_gpu529(*args) if legacy else d.avs_llama_context551(*args,gpu)
  self.assertEqual(d.test_live(),0);return rc
 def test_tiers_on_both_backends(self):
  for backend,d in self.libs.items():
   self.assertEqual(d.avs_llama_context551_abi(),551)
   for n,limit,tier in ((10,32,4096),(5000,32,8192),(12000,4096,16384)):
    with self.subTest(backend=backend,tier=tier):
     self.assertEqual(self.invoke(d,n,limit,tier),0);self.assertEqual(self.out.read_text(),'aa');self.out.unlink()
 def test_long_output(self):
  d=self.libs['vulkan'];self.assertEqual(self.invoke(d,10,700,4096,601),0);self.assertEqual(len(self.out.read_bytes()),600);self.out.unlink()
  self.assertEqual(self.invoke(d,10,4096,8192,4096),0);self.assertEqual(len(self.out.read_bytes()),4095)
 def test_limits_and_legacy(self):
  d=self.libs['metal'];self.assertEqual(self.invoke(d,10,513,4096,legacy=True),-20);self.assertFalse(self.out.exists())
  self.assertEqual(self.invoke(d,10,4097,8192),-20);self.assertFalse(self.out.exists())
  self.assertEqual(self.invoke(d,12289,4096,16384),-6);self.assertFalse(self.out.exists())
  self.assertEqual(self.invoke(d,10,32,4096,legacy=True),0)
 def test_missing_proof_no_output(self):
  d=self.libs['vulkan'];d.mode529(1,0);self.assertEqual(self.invoke(d,5000,1024,8192),-30);self.assertFalse(self.out.exists())
 def test_cpu_route_and_cancel(self):
  d=self.libs['metal'];self.assertEqual(self.invoke(d,5000,1024,8192,gpu=0),0);self.assertEqual(d.device529(),0);self.out.unlink();self.cancel.touch();self.assertEqual(self.invoke(d,5000,1024,8192),-2);self.assertFalse(self.out.exists())
if __name__=='__main__':unittest.main(verbosity=2)
