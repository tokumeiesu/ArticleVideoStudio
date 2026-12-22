"""Host CPU numerical reference and explicit MPS admission tests. No emulated GPU success."""
import pathlib,sys,tempfile,zipfile,unittest,copy
from unittest.mock import patch,Mock
ROOT=pathlib.Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
VENDOR=tempfile.TemporaryDirectory();zipfile.ZipFile(ASSETS/'Packaging-E11c-25.0.zip').extractall(VENDOR.name)
sys.path[:0]=[VENDOR.name,str(ASSETS)]
import native_torch as t
from native_numpy import tensor_graph
try:import torch
except ImportError:torch=None
try:import numpy
except ImportError:numpy=None

def graph():
 return {'1':{'class_type':'EmptyImage','inputs':{'width':11,'height':9,'batch_size':1,'color':0x123456}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'test'}}}
class GateTests(unittest.TestCase):
 def test_reference_unchanged(self):
  old=ROOT.parent/'Source/Common/avs_dependencies_e11c.py'
  if old.exists():self.assertEqual(old.read_bytes(),(ASSETS/old.name).read_bytes())
  self.assertIn('def torch_tensor_probe(torch)',(ASSETS/'avs_dependencies_e11c.py').read_text())
 def test_nonapple_reject(self):
  with patch.object(t.sys,'platform','linux'),self.assertRaisesRegex(ValueError,'Apple Silicon'):t.verify_device(Mock(),'mps')
 def test_mps_unavailable_reject(self):
  for built,available in [(False,False),(True,False)]:
   m=Mock();m.backends.mps.is_built.return_value=built;m.backends.mps.is_available.return_value=available
   with patch.object(t.sys,'platform','darwin'),patch.object(t.platform,'machine',return_value='arm64'),self.assertRaisesRegex(ValueError,'fallback refused'):t.verify_device(m,'mps')
 def test_dispatch_approval_and_receipt(self):
  root=pathlib.Path('/unused');req=dict(op='torch_device_probe',device='mps',lock={'fixture':True},approved=True)
  with patch.object(t,'abi',return_value='osx-arm64-cp312'),patch.object(t,'lock_check'),patch.object(t,'record',return_value=req['lock']),patch.object(t,'execute',return_value={'tensor_device':'mps'}) as run:
   with self.assertRaises(ValueError):t.dispatch(dict(req,approved=False),root,None)
   with self.assertRaises(ValueError):t.dispatch(dict(req,lock={}),root,None)
   with self.assertRaises(ValueError):t.dispatch(dict(req,device='cuda'),root,None)
   run.assert_not_called();self.assertEqual(t.dispatch(req,root,None),{'tensor_device':'mps'});run.assert_called_once_with(root/'installed'/'site',None,device='mps')
 def test_graph_dispatch(self):
  root=pathlib.Path('/unused');req=dict(op='torch_graph',device='mps',lock={},approved=True,workflow=graph())
  with patch.object(t,'abi',return_value='linux-x64-cp312'),patch.object(t,'lock_check'),patch.object(t,'record',return_value={}),patch.object(t,'execute') as run:
   with self.assertRaises(ValueError):t.dispatch(req,root,None)
   run.assert_not_called()
   t.dispatch(dict(req,device='cpu'),root,None);run.assert_called_once_with(root/'installed'/'site',req['workflow'],device='cpu')
 def test_custom_device_refused(self):
  with self.assertRaisesRegex(ValueError,'unsupported'):t.execute(pathlib.Path('/unused'),custom=lambda _:None,device='mps')
 def test_wiring(self):
  lib=ROOT/'Flutter/lib';e=(lib/'environment_embedded_python.dart').read_text();a=(lib/'ai_production.dart').read_text();s=(lib/'environment_setup.dart').read_text();n=(ASSETS/'native_torch.py').read_text()
  self.assertIn("'op':'torch_device_probe','device':'mps'",e);self.assertIn('setupPrivateTorchMetal(context)',s);self.assertIn("'device':device",e);self.assertIn("result['tensor_device']!=device",a);self.assertIn("PYTORCH_ENABLE_MPS_FALLBACK='0'",n);self.assertIn('torch.mps.synchronize()',n)
@unittest.skipIf(torch is None,'real torch unavailable')
class RealCpuTests(unittest.TestCase):
 def test_reference_arithmetic(self):
  self.assertTrue(t.torch_tensor_probe(torch)['passed']);r=t.device_trial(torch,'cpu');self.assertTrue(r['passed']);self.assertEqual(r['device'],'cpu')
 def test_pixel_identity(self):
  for color in (0,0xffffff,0x123456,0x7f80ff):
   g=graph();g['1']['inputs']['color']=color
   old=tensor_graph(torch,g,backend='torch');new=tensor_graph(torch,g,backend='torch',tensor=t.DeviceImageTensor(torch,'cpu'));self.assertEqual(old,new)
 def test_device_dtype_shape(self):
  a=t.DeviceImageTensor(torch,'cpu');x=a.empty(4,3,0x123456);self.assertEqual(tuple(x.shape),(1,3,4,3));self.assertEqual(x.device.type,'cpu')
  for wrong in (x.double(),torch.zeros((2,3,4,3)),torch.zeros((1,129,4,3))):
   with self.assertRaises(ValueError):a.check(wrong)
  with self.assertRaises(ValueError):t.DeviceImageTensor(torch,'mps').check(x)
 def test_reject_bad_graph(self):
  g=graph();g['2']['class_type']='KSampler'
  with self.assertRaises(ValueError):tensor_graph(torch,g,backend='torch',tensor=t.DeviceImageTensor(torch,'cpu'))
 def test_blend_and_multiple_outputs(self):
  from environment298_graph_batch import solid,check_png
  for weight in (0,1,25,50,99,100):
   g=solid();g['mix']['inputs']['weight']=weight
   from avs_graph_e11c4c import builtin_outputs
   expected=builtin_outputs(g)
   for module,name,adapter in [(torch,'torch',None),(torch,'torch',t.DeviceImageTensor(torch,'cpu'))]:
    actual=tensor_graph(module,g,backend=name,tensor=adapter)['outputs']
    self.assertEqual([o['node'] for o in actual],[o['node'] for o in expected])
    for out,e in zip(actual,expected):check_png(self,out,e['rgb'])
 def test_expanded_graph_rejects_invalid(self):
  from environment298_graph_batch import solid
  for mode in ('weight','size','cycle','orphan','too_many'):
   g=solid()
   if mode=='weight':g['mix']['inputs']['weight']=True
   if mode=='size':g['b']['inputs']['width']=8
   if mode=='cycle':g['mix']['inputs']['a']=['invert',0]
   if mode=='orphan':g['unused']=copy.deepcopy(g['a'])
   if mode=='too_many':
    for k in range(3):g['extra'+str(k)]=copy.deepcopy(g['saveA'])
   with self.assertRaises(ValueError):tensor_graph(torch,g,backend='torch')
@unittest.skipIf(numpy is None,'real NumPy unavailable')
class RealNumpyTests(unittest.TestCase):
 def test_numpy_blend(self):
  from environment298_graph_batch import solid,check_png
  from avs_graph_e11c4c import builtin_outputs
  for weight in (0,1,25,50,99,100):
   g=solid();g['mix']['inputs']['weight']=weight
   expected=builtin_outputs(g);actual=tensor_graph(numpy,g)['outputs']
   self.assertEqual([o['node'] for o in actual],[o['node'] for o in expected])
   for out,e in zip(actual,expected):check_png(self,out,e['rgb'])
@unittest.skipUnless(torch is not None and sys.platform=='darwin' and t.platform.machine().lower()=='arm64' and torch.backends.mps.is_available(),'actual Apple Silicon MPS unavailable')
class RealMetalTests(unittest.TestCase):
 def test_actual_mps(self):
  # Real MPS execution only; not counted on non-Apple hosts.
  t.verify_device(torch,'mps');result=t.device_trial(torch,'mps')
  self.assertEqual(result['device'],'mps');self.assertTrue(result['passed'] and result['comfy_tensor_nodes_verified'])
if __name__=='__main__':unittest.main(verbosity=2)
