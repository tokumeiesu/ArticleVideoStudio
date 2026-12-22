"""Actual CPU regression, Metal admission/receipt rejection and optional real MPS.
No mocked GPU result is counted as hardware execution."""
import copy,hashlib,json,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
from comfy_custom_mixed450 import fixture,request,read,g,desktop,nt,np,torch,ImageTensorE11c4b,CODE
from native_numpy import BoundedImageTensor

class Metal453(unittest.TestCase):
 def setUp(self):
  self.temp=tempfile.TemporaryDirectory();self.root=Path(self.temp.name);self.lock=fixture(self.root);self.entries=desktop.lock_entries(self.lock)
 def tearDown(self):self.temp.cleanup()
 def test_plan_no_import_and_device_mismatch(self):
  entries=desktop.lock_entries(fixture(self.root,'raise RuntimeError("do not import")\n'))
  q=dict(request(),device='mps');p=g.execute_custom(q,self.root,entries,plan_versions={'torch':torch.__version__});self.assertFalse(p['executed']);self.assertEqual(p['mixed_requested_device453'],'mps')
  for req,backend in [(q,'numpy'),(dict(q,device='cuda'),'torch')]:
   with self.assertRaises(ValueError):g.execute_custom(req,self.root,entries,plan_versions={backend:'1.0'})
  with self.assertRaisesRegex(ValueError,'receipt mismatch'):g.execute_custom(dict(q,op='custom_execute',approved=True),self.root,entries,tensor=ImageTensorE11c4b(torch,'torch'))
 def test_cpu_contract_and_bad_tensor(self):
  q=dict(request(),op='custom_execute',approved=True)
  out=g.execute_custom(q,self.root,self.entries,tensor=ImageTensorE11c4b(torch,'torch'));self.assertEqual(out['mixed_requested_device453'],'cpu');self.assertEqual(out['mixed_image_device450'],'cpu');self.assertEqual(read(out['outputs'][0])[0],(8,2))
  with self.assertRaises(ValueError):BoundedImageTensor(torch,'torch','mps',512).check(torch.zeros((1,1,1,3)))
 def test_dispatch_gates(self):
  desc={'packages':[{'name':'torch','version':torch.__version__}]};base=self.root/'runtime';key=hashlib.sha256(json.dumps(desc,sort_keys=True,separators=(',',':')).encode()).hexdigest();cache=base/'torch-wheel-cache-v1'/key;cache.mkdir(parents=True);lock=fixture(cache)
  q=dict(request(),op='torch_custom_plan',descriptor=desc,device='mps')
  with patch.object(nt,'record',return_value=desc),patch.object(nt,'abi',return_value='linux-x64-cp312'),patch.object(nt,'execute') as run:
   with self.assertRaisesRegex(ValueError,'Apple Silicon'):desktop.torch_custom(q,base)
   run.assert_not_called()
  with patch.object(nt,'record',return_value=desc),patch.object(nt,'abi',return_value='osx-arm64-cp312'),patch.object(nt,'execute',side_effect=ValueError('MPS unavailable')) as run:
   p=desktop.torch_custom(q,base);self.assertEqual(p['mixed_requested_device453'],'mps');run.assert_not_called()
   r=dict(q,op='torch_custom_execute',lock=lock,approved=True)
   with self.assertRaises(ValueError):desktop.torch_custom(dict(r,approved=False),base)
   run.assert_not_called()
   with self.assertRaisesRegex(ValueError,'MPS unavailable'):desktop.torch_custom(r,base)
   self.assertEqual(run.call_count,1);self.assertEqual(run.call_args.kwargs['device'],'mps');self.assertIs(run.call_args.kwargs['allow_mixed_custom_mps453'],True)
 def test_generic_custom_still_rejects_mps(self):
  with self.assertRaisesRegex(ValueError,'unsupported'):nt.execute(Path('/unused'),custom=lambda _:None,device='mps')
 @unittest.skipUnless(sys.platform=='darwin' and nt.platform.machine().lower()=='arm64' and torch.backends.mps.is_available(),'actual Apple Silicon MPS unavailable')
 def test_actual_mps_wheel(self):
  nt.verify_device(torch,'mps');q=dict(request(),op='custom_execute',approved=True,device='mps')
  with torch.inference_mode():
   result=g.execute_custom(q,self.root,self.entries,tensor=nt.DeviceImageTensor(torch,'mps'));torch.mps.synchronize()
  self.assertEqual(result['mixed_image_device450'],'mps');self.assertEqual(result['mixed_requested_device453'],'mps');self.assertEqual(read(result['outputs'][0]),((8,2),b''.join(bytes([v])*6 for v in (0,48,144,192))*2))
  bad=CODE.replace('return (image,)','return (image.to("cpu"),)');entries=desktop.lock_entries(fixture(self.root,bad))
  with self.assertRaises(ValueError):g.execute_custom(q,self.root,entries,tensor=nt.DeviceImageTensor(torch,'mps'))
if __name__=='__main__':unittest.main(verbosity=2)
