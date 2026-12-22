"""GPU admission and profile isolation. No GPU emulation is reported as device inference."""
import json,sys,tempfile,unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_gpu527 as g,native_torch as t,comfy_model_store509 as m,comfy_dependencies484 as d
from _avs_packaging_e11c.tags import Tag
class GPU(unittest.TestCase):
 def test_approval_and_platform(self):
  with patch.object(g.sys,'platform','win32'):
   self.assertEqual(g.device527({}),'cpu')
   with self.assertRaisesRegex(ValueError,'approval'):g.device527({'gpu_device527':'cuda'})
   self.assertEqual(g.device527({'gpu_device527':'cuda','approved':True}),'cuda')
  with patch.object(g.sys,'platform','ios'),self.assertRaises(ValueError):g.device527({'gpu_device527':'cuda','approved':True})
 def test_vulkan_requires_actual_cli(self):
  with tempfile.TemporaryDirectory() as tmp:
   p=Path(tmp);(p/'comfy').mkdir();f=p/'comfy/cli_args.py';f.write_text('# --vulkan\n')
   with self.assertRaisesRegex(ValueError,'Vulkan CLI'):g.gpu_args527('vulkan',p)
   f.write_text("parser.add_argument('--vulkan')")
   self.assertEqual(g.gpu_args527('vulkan',p),['--vulkan'])
   self.assertEqual(g.gpu_args527('cpu',p),['--cpu']);self.assertEqual(g.gpu_args527('mps',p),[])
 def test_model_device_mismatch(self):
  with patch.dict(sys.modules,{'comfy.model_management':SimpleNamespace(get_torch_device=lambda:SimpleNamespace(type='cpu'))}):
   with self.assertRaisesRegex(ValueError,'mismatch'):g.gpu_model_device527('cuda')
 def test_cpu_runtime_refuses_gpu(self):
  import torch
  if torch.cuda.is_available() or torch.backends.mps.is_available():self.skipTest('CPU-only host required')
  for device in ('cuda','mps','vulkan'):
   with self.assertRaises((ValueError,RuntimeError,NotImplementedError)):g.gpu_probe527(torch,device)
 def test_profile_and_cache_separation(self):
  with tempfile.TemporaryDirectory() as tmp,patch.object(t.sys,'platform','win32'),patch.object(t.platform,'machine',return_value='AMD64'),patch.object(t,'sys_tags',return_value=[Tag('cp312','cp312','win_amd64')]):
   p=Path(tmp);cpu=t.torch_path527(p);cache=d.cache_dir(p);self.addCleanup(t.configure527,'default');t.configure527('cu128')
   self.assertNotEqual(t.torch_path527(p),cpu);self.assertNotEqual(d.cache_dir(p),cache)
   def html(version,profile):return f'<a href="https://download.pytorch.org/whl/{profile}/torch-{version}-cp312-cp312-win_amd64.whl#sha256={"a"*64}">wheel</a>'.encode()
   self.assertEqual(t.select_torch(html('2.10.0+cu128','cu128'))['version'],'2.10.0+cu128')
   with self.assertRaises(ValueError):t.select_torch(html('2.10.0+cpu','cpu'))
   t.configure527('default')
 def test_cuda_pending_requires_gpu_proof(self):
  with tempfile.TemporaryDirectory() as tmp,patch.object(t,'PROFILE527','cu128'),patch.object(t,'lock_check'):
   p=Path(tmp);pending=p/'pending286';pending.mkdir();(pending/'site').mkdir();(pending/'site/x').write_text('new');token='a'*32;(pending/'token').write_text(token);lock={'fixture':True};(pending/'receipt.json').write_text(json.dumps(dict(lock=lock,files=t.inventory(pending/'site'))));old=p/'installed';old.mkdir();(old/'old').write_text('keep')
   result={'tensor':{'passed':True,'pytorch_verified':True},'selected_image_probe':True}
   with patch.object(t,'execute',return_value=result),self.assertRaisesRegex(ValueError,'tensor verification'):
    t.pending_operation({'op':'torch_probe_pending','pending':token},p,lock)
   self.assertFalse((pending/'probe.json').exists());self.assertTrue((old/'old').exists())
   (pending/'probe.json').write_text(json.dumps(dict(token=token,result=result)))
   with self.assertRaisesRegex(ValueError,'pending probe mismatch'):t.pending_operation({'op':'torch_commit_pending','pending':token},p,lock)
   self.assertTrue((old/'old').exists())
 def test_full_bundled_source(self):
  def read(n):return (A/(n+'.py')).read_text()
  prefix='\n'.join(read(n) for n in ('comfy_source480','comfy_frontend481','comfy_mobile492'))
  registry='import types as _avs_types513\n_avs_registry513=_avs_types513.ModuleType("avs_registry513")\n_avs_registry513.__dict__.update(globals())\nexec(compile('+json.dumps(read('comfy_registry485'),ensure_ascii=False)+',"avs_registry513","exec"),_avs_registry513.__dict__)'
  code='\n'.join([prefix,registry]+[read(n) for n in ('comfy_mobile493','comfy_native494','comfy_native495','comfy_model_store509','comfy_manager_commands518','comfy_gpu527','comfy_backend507','comfy_ios_identity521','comfy_ios_session521')]);self.assertLess(len(code.encode()),200000);compile(code,'mobile527','exec');print('Full bundled source:',len(code.encode()),'bytes')
 def test_mobile_manager_lookup(self):
  with tempfile.TemporaryDirectory() as tmp:
   base=Path(tmp)/'ai-runtime';base.mkdir();root=base/'comfy-upstream-v1';root.mkdir();session=base/'session';session.mkdir();models=m.model_store509(base);(models/'unet').mkdir();(models/'unet/model.gguf').touch()
   req=dict(root=str(root),op='mobile_backend_session508',manager515=True,manager_approved515=True,shared_models509=False,manager_shared_models527=True)
   self.assertEqual(m.shared_model_args509(req),[])
   a=m.manager_model_args527(req,session);self.assertEqual(a[0],'--extra-model-paths-config');c=json.loads(Path(a[1]).read_text())['avs_shared_models'];self.assertEqual(c['base_path'],str(models));self.assertEqual(c['diffusion_models'],'unet');self.assertFalse(c['is_default'])
   with self.assertRaisesRegex(ValueError,'approval'):m.manager_model_args527(dict(req,manager_approved515=False),session)
   self.assertEqual(m.manager_model_args527(dict(req,manager_shared_models527=False),session),[])
   (models/'bad').symlink_to(session)
   with self.assertRaisesRegex(ValueError,'linked'):m.manager_model_args527(req,session)
if __name__=='__main__':unittest.main(verbosity=2)
