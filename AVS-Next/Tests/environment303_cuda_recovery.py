"""Real filesystem interruption/restart fixtures; no SDK, NVML hardware or Flutter."""
import json,os,pathlib,runpy,subprocess,sys,tempfile,threading,unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
SCRIPT=ROOT/'Flutter/assets/environment/diffusion_job.py';D=runpy.run_path(str(SCRIPT));M=D['M'];REV=D['WINDOWS_CUDA_REVISION'];MARK=D['REPAIR_MARKER'];G=1024**3;MB=1024**2
class Recovery(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.r=pathlib.Path(self.tmp.name)
 def fixture(self,name,old=True):
  root=self.r/name;root.mkdir();target=root/REV;candidate=root/'candidate';candidate.mkdir();(candidate/'new').write_bytes(b'new');(root/'model.json').write_bytes(b'model');
  if old:target.mkdir();(target/'old').write_bytes(b'old');(root/'python.json').write_bytes(b'old selection')
  return root,target,candidate
 def child(self,root,phase,mode):
  # Terminate immediately after a real rename, without exception cleanup.
  code='''import os,pathlib,runpy,sys,threading
from unittest.mock import patch
d=runpy.run_path(sys.argv[1]);root=pathlib.Path(sys.argv[2]);phase=int(sys.argv[3]);mode=sys.argv[4];n=0;original=pathlib.Path.rename
def rename(p,dst):
 global n
 result=original(p,dst);n+=1
 if n==phase:os._exit(73)
 return result
with patch.object(pathlib.Path,'rename',rename),patch.dict(d['M'],{'verify':lambda *a:None}):
 if mode=='publish':d['publish_cuda_repair'](root,root/'candidate',root/d['WINDOWS_CUDA_REVISION'],threading.Event())
 else:d['recover_cuda_repair'](root)
'''
  p=subprocess.run([sys.executable,'-B','-c',code,str(SCRIPT),str(root),str(phase),mode],capture_output=True,timeout=20)
  self.assertEqual(p.returncode,73,p.stderr.decode())
 def assert_old(self,root,target):
  self.assertEqual((target/'old').read_bytes(),b'old');self.assertEqual((root/'python.json').read_bytes(),b'old selection');self.assertEqual((root/'model.json').read_bytes(),b'model');self.assertFalse(list(root.glob('.cuda-repair-backup-*/'+MARK)))
 def test_crash_after_each_publication_rename(self):
  for phase in (1,2,3):
   with self.subTest(phase=phase):
    root,target,candidate=self.fixture(str(phase));self.child(root,phase,'publish');D['recover_cuda_repair'](root);D['recover_cuda_repair'](root);self.assert_old(root,target)
    if phase==3:self.assertEqual(next(root.glob('.cuda-repair-backup-*/interrupted-runtime/new')).read_bytes(),b'new')
 def test_crash_during_rollback_is_restartable(self):
  for phase in (1,2,3):
   root,target,candidate=self.fixture('rollback'+str(phase));self.child(root,3,'publish');self.child(root,phase,'recover');D['recover_cuda_repair'](root);self.assert_old(root,target)
 def test_new_install_no_previous(self):
  root,target,candidate=self.fixture('new',False);self.child(root,1,'publish');D['recover_cuda_repair'](root);self.assertFalse(target.exists());self.assertFalse((root/'python.json').exists());self.assertEqual(next(root.glob('.cuda-repair-backup-*/interrupted-runtime/new')).read_bytes(),b'new')
 def test_commit_not_rolled_back(self):
  root,target,candidate=self.fixture('commit')
  with patch.dict(M,{'verify':lambda *a:None}):D['publish_cuda_repair'](root,candidate,target,threading.Event())
  D['recover_cuda_repair'](root);self.assertEqual((target/'new').read_bytes(),b'new');self.assertFalse((root/'python.json').exists());self.assertEqual(next(root.glob('.cuda-repair-backup-*/runtime/old')).read_bytes(),b'old')
 def test_invalid_journal_preserves_both(self):
  root,target,candidate=self.fixture('invalid');self.child(root,3,'publish');marker=next(root.glob('.cuda-repair-backup-*/'+MARK));marker.write_text('{"schema":303,"runtime":true,"selection":true,"path":"../outside"}')
  with self.assertRaises(ValueError):D['recover_cuda_repair'](root)
  self.assertTrue((target/'new').exists());self.assertTrue(next(root.glob('.cuda-repair-backup-*/runtime/old')).exists())
 def test_conflicting_markers_refuse_before_rename(self):
  root,target,candidate=self.fixture('multiple');self.child(root,3,'publish');backup=root/'.cuda-repair-backup-conflict';backup.mkdir();(backup/MARK).write_text('{"schema":303,"runtime":true,"selection":true}')
  with self.assertRaisesRegex(ValueError,'Multiple'):D['recover_cuda_repair'](root)
  self.assertTrue((target/'new').exists())
 def test_wrong_member_type_refuses_before_rename(self):
  root,target,candidate=self.fixture('wrong');self.child(root,3,'publish');(root/'python.json').mkdir()
  with self.assertRaises(ValueError):D['recover_cuda_repair'](root)
  self.assertTrue((target/'new').exists())
 def test_symlink_marker_refused(self):
  root,target,candidate=self.fixture('symlink');self.child(root,3,'publish');marker=next(root.glob('.cuda-repair-backup-*/'+MARK));other=root/'other';marker.rename(other);marker.symlink_to(other)
  with self.assertRaises(ValueError):D['recover_cuda_repair'](root)
  self.assertTrue((target/'new').exists())
 def test_vram_policy_matches_legacy(self):
  legacy=(ROOT.parent/'Source/Common/StudioInferenceMemoryR123a.cs').read_text();self.assertIn('EditingDeviceReserve=256*MiB',legacy);self.assertIn('available/10+(available%10==0?0:1)',legacy)
  for model in (16,2*G,5*G):
   for free in (1,2*G,4*G,5*G,8*G,12*G):
    self.assertEqual(D['cuda_guard'](model,(89,free,12*G)),89)
 def test_source_wiring(self):
  lib=ROOT/'Flutter/lib';s=(lib/'inference_memory.dart').read_text();gui=(lib/'environment_diffusion.dart').read_text();self.assertIn('deviceProbe?.call()',s);self.assertIn('devicePool:need.devicePool,device:need.device>0?(device??0):null',s);self.assertIn("if(backend=='cuda')return inferenceMemory.runExclusiveSetup",gui);self.assertNotIn("devicePool:'nvidia-single-0'",gui);self.assertIn('reservedDevice', (lib/'environment_setup.dart').read_text())
  for p in (ROOT/'Adapters').glob('*/native_library.dart'):self.assertIn('environmentCudaAvailableBytes()',p.read_text())
  win=(ROOT/'Adapters/Windows/native_library.dart').read_text();self.assertIn('System32/nvml.dll',win);self.assertIn('nvmlShutdown',win);self.assertIn('count.value!=1',win)
if __name__=='__main__':unittest.main(verbosity=2)
