"""Actual CPU selected-image tensors; MPS only tested on actual Apple hardware."""
import json,random,sys,unittest
from pathlib import Path
from unittest.mock import patch
from environment306_pixel_graph import A,ROOT,request,pixels,node,assert_legacy_graph_except_custom
from avs_graph_e11c4c import builtin_pixel_dag,selected_pixel_plan
import native_numpy as n
import native_torch as t
try:import numpy as np
except ImportError:np=None
try:import torch;torch.set_num_threads(2)
except ImportError:torch=None

def fixture(w=128,h=128):
    r=random.Random(307);q=request(w,h,r.randbytes(w*h*3),r.randbytes(w*h*3))
    q['workflow']['sc']=node('SaveImage',images=['a',0],filename_prefix='Original A')
    q['workflow']['sd']=node('SaveImage',images=['b',0],filename_prefix='Original B');return q

def compare(test,module,backend,*,tensor=None):
    q=fixture();g=q['workflow'];i=q['images']
    for weight in range(101):
        g['mix']['inputs']['weight']=weight
        r=n.tensor_graph(module,g,backend=backend,tensor=tensor,images=i)
        test.assertTrue(r['selected_image_verified']);test.assertEqual(r['tensor_backend'],backend)
        test.assertEqual([pixels(o) for o in r['outputs']],[pixels(o) for o in builtin_pixel_dag(g,i)])
    test.assertTrue(n.selected_tensor_trial(module,backend,tensor=tensor))

class Preflight(unittest.TestCase):
    def test_legacy_contract(self):
        self.assertEqual((A/'avs_dependencies_e11c.py').read_bytes(),(ROOT.parent/'Source/Common/avs_dependencies_e11c.py').read_bytes())
        assert_legacy_graph_except_custom(self)
    def test_limits(self):
        q=fixture(129,1);self.assertEqual(len(builtin_pixel_dag(q['workflow'],q['images'])),4)
        with self.assertRaises(ValueError):selected_pixel_plan(q['workflow'],q['images'],limit=128)
        for kind in ('path','extra','orphan','bad_link','cycle','custom','invalid_hex','different_size','null'):
            q=fixture(2,1);g=q['workflow'];i=q['images']
            if kind=='path':g['a']['inputs']['path']='file.png'
            elif kind=='extra':i['x']=i['a']
            elif kind=='orphan':g['unused']=node('EmptyImage',width=2,height=1,batch_size=1,color=0)
            elif kind=='bad_link':g['mix']['inputs']['a']=['a',1]
            elif kind=='cycle':g['mix']['inputs']['a']=['inv',0]
            elif kind=='custom':g['inv']['class_type']='AVSPythonCustomImage'
            elif kind=='invalid_hex':i['a']['rgb_hex']='x'*12
            elif kind=='different_size':i['a'].update(width=1,height=2)
            else:i=None
            with self.subTest(kind=kind),self.assertRaises(ValueError):selected_pixel_plan(g,i,limit=128)
    def test_numpy_dispatch(self):
        q=fixture(2,1);req=dict(op='numpy_pixel_graph',workflow=q['workflow'],images=q['images'],descriptor={'fixture':True},approved=True);root=Path('/unused')
        with patch.object(n,'validate_descriptor',side_effect=lambda x:x),patch.object(n,'record',return_value=req['descriptor']),patch.object(n,'cached',return_value=b'wheel'),patch.object(n,'run_numpy',return_value={'ok':True}) as run:
            for bad in (dict(req,approved=False),dict(req,descriptor={}),dict(req,images=None),dict(req,path='forbidden'),dict(req,op='numpy_graph')):
                with self.assertRaises(ValueError):n.dispatch(bad,root,None,None,None)
            run.assert_not_called();self.assertTrue(n.dispatch(req,root,None,None,None)['ok']);run.assert_called_once_with(req['descriptor'],b'wheel',q['workflow'],images=q['images'])
    def test_torch_dispatch(self):
        q=fixture(2,1);root=Path('/unused');req=dict(op='torch_pixel_graph',workflow=q['workflow'],images=q['images'],lock={'fixture':True},approved=True,device='cpu')
        with patch.object(t,'abi',return_value='linux-x64-cp312'),patch.object(t,'lock_check'),patch.object(t,'record',return_value=req['lock']),patch.object(t,'execute',return_value={'ok':True}) as run:
            for bad in (dict(req,approved=False),dict(req,lock={}),dict(req,images=None),dict(req,device='mps'),dict(req,device='cuda'),dict(req,path='forbidden'),dict(req,op='torch_graph')):
                with self.assertRaises(ValueError):t.dispatch(bad,root,None)
            run.assert_not_called();self.assertTrue(t.dispatch(req,root,None)['ok']);run.assert_called_once_with(root/'installed'/'site',q['workflow'],device='cpu',images=q['images'])
    def test_mobile_stays_data_only(self):
        from mobile_builtin import dispatch
        q=fixture(2,1)
        for op in ('torch_pixel_graph','numpy_pixel_graph'):self.assertFalse(json.loads(dispatch(json.dumps(dict(q,op=op))))['ok'])
        self.assertTrue(json.loads(dispatch(json.dumps(q)))['ok'])
    def test_source_wiring(self):
        lib=ROOT/'Flutter/lib';g=(lib/'generation_docks.dart').read_text();e=(lib/'environment_embedded_python.dart').read_text();a=(lib/'ai_production.dart').read_text()
        for name in ('prepareTorchGraph','prepareNumpyGraph'):self.assertIn(name+'(context,graph,module:module,images:images,mixedEdge451:mixed450?selectedMixedEdge451:128)',g)
        for op in ('torch_pixel_graph','numpy_pixel_graph'):self.assertIn(op,e);self.assertIn(op,a)
        self.assertIn("result['selected_image_verified']!=true",a);self.assertIn("result['selected_image_probe']!=true",e)
@unittest.skipIf(np is None,'real NumPy unavailable')
class Numpy(unittest.TestCase):
    def test_real_numpy(self):compare(self,np,'numpy')
    def test_four_inputs(self):
        q=fixture(5,3);g=q['workflow'];i=q['images'];r=random.Random(308)
        for k in ('c','d'):
            g[k]=node('AVSLoadImage');i[k]=dict(width=5,height=3,rgb_hex=r.randbytes(45).hex())
        g['mix2']=node('AVSBlendSolidImages',a=['c',0],b=['d',0],weight=61)
        g['mix3']=node('AVSBlendSolidImages',a=['mix',0],b=['mix2',0],weight=83)
        g['inv']['inputs']['image']=['mix3',0]
        self.assertTrue(n.tensor_graph(np,g,images=i)['selected_image_verified'])
    def test_pixel_mismatch(self):
        q=fixture(2,1)
        with patch.object(n,'_png_pixels',return_value=b'incorrect PNG'),self.assertRaisesRegex(ValueError,'reference mismatch'):n.tensor_graph(np,q['workflow'],images=q['images'])
@unittest.skipIf(torch is None,'real torch unavailable')
class Torch(unittest.TestCase):
    def test_real_torch(self):
        with torch.inference_mode():compare(self,torch,'torch')
    def test_explicit_cpu_device(self):
        q=fixture(17,13);adapter=t.DeviceImageTensor(torch,'cpu')
        with torch.inference_mode(),patch.object(adapter,'check',wraps=adapter.check) as check:
            self.assertTrue(n.tensor_graph(torch,q['workflow'],'torch',tensor=adapter,images=q['images'])['selected_image_verified']);self.assertTrue(all(c.args[0].device.type=='cpu' for c in check.call_args_list))
    def test_actual_mps(self):
        if not (sys.platform=='darwin' and t.platform.machine().lower()=='arm64' and torch.backends.mps.is_available()):self.skipTest('actual MPS unavailable')
        t.verify_device(torch,'mps')
        with torch.inference_mode():compare(self,torch,'torch',tensor=t.DeviceImageTensor(torch,'mps'));torch.mps.synchronize()
if __name__=='__main__':unittest.main(verbosity=2)
