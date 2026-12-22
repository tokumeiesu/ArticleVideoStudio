"""Real NumPy/Torch CPU bounded HD standard graph. Real MPS only on Apple."""
import json,sys,unittest
from pathlib import Path
from unittest.mock import patch
from environment308_hd_rgb import single,four,node,rows,pixels,ROOT,A,assert_legacy_graph_except_custom
from avs_graph_e11c4c import builtin_pixel_dag
from avs_dependencies_e11c import ImageTensorE11c4b
import native_numpy as n
import native_torch as t
import numpy as np
import torch
torch.set_num_threads(2)

class HdTensor(unittest.TestCase):
    def compare(self,mod,backend,adapter=None):
        for q in (single(),four()):
            with self.subTest(backend=backend,outputs=len([v for v in q['workflow'].values() if v['class_type']=='SaveImage'])):
                r=n.tensor_graph(mod,q['workflow'],backend=backend,tensor=adapter,images=q['images'])
                self.assertTrue(r['selected_image_verified']);self.assertEqual([pixels(o) for o in r['outputs']],[pixels(o) for o in builtin_pixel_dag(q['workflow'],q['images'])]);self.assertTrue(2097152<len(json.dumps(r).encode())<5242880)
        self.assertTrue(n.high_resolution_tensor_trial(mod,backend,tensor=adapter))
    def test_numpy_hd(self):self.compare(np,'numpy')
    def test_torch_hd(self):
        with torch.inference_mode():self.compare(torch,'torch')
    def test_mps_hd(self):
        if not (sys.platform=='darwin' and t.platform.machine().lower()=='arm64' and torch.backends.mps.is_available()):self.skipTest('real Apple MPS unavailable')
        t.verify_device(torch,'mps')
        with torch.inference_mode():self.compare(torch,'torch',t.DeviceImageTensor(torch,'mps',1024));torch.mps.synchronize()
    def test_solid_hd(self):
        g={'a':node('EmptyImage',width=1024,height=512,batch_size=1,color=0x102030),'b':node('ImageInvert',image=['a',0]),'s':node('SaveImage',images=['b',0],filename_prefix='HD')}
        for mod,kind in ((np,'numpy'),(torch,'torch')):
            self.assertEqual(pixels(n.tensor_graph(mod,g,kind)['outputs'][0]),b'\xef\xdf\xcf'*(1024*512))
    def test_budget_before_allocation(self):
        q=single();g=q['workflow'];g['s2']=node('SaveImage',images=['a',0],filename_prefix='Duplicate')
        with patch.object(n.BoundedImageTensor,'empty',side_effect=AssertionError('must not allocate')),patch.object(np,'frombuffer',side_effect=AssertionError('must not upload')):
            with self.assertRaisesRegex(ValueError,'output pixel budget'):n.tensor_graph(np,g,images=q['images'])
            g.pop('s2');g['b']=node('EmptyImage',width=1024,height=1024,batch_size=1,color=0);g['mix']=node('AVSBlendSolidImages',a=['a',0],b=['b',0],weight=1);g['inv']['inputs']['image']=['mix',0]
            with self.assertRaisesRegex(ValueError,'source pixel budget'):n.tensor_graph(np,g,images=q['images'])
        with self.assertRaises(ValueError):n.standard_tensor_plan(single(1025,1)['workflow'],single(1025,1)['images'])
    def test_legacy_contract_and_type(self):
        self.assertEqual((A/'avs_dependencies_e11c.py').read_bytes(),(ROOT.parent/'Source/Common/avs_dependencies_e11c.py').read_bytes());assert_legacy_graph_except_custom(self)
        with self.assertRaises(ValueError):ImageTensorE11c4b(np,'numpy').check(np.zeros((1,129,1,3),np.float32))
        for adapter,make in ((n.BoundedImageTensor(np,'numpy'),lambda:np.zeros((1,129,1,3),np.float32)),(t.DeviceImageTensor(torch,'cpu',1024),lambda:torch.zeros((1,129,1,3)))):
            x=make();adapter.check(x);x[0,0,0,0]=float('nan')
            with self.assertRaises(ValueError):adapter.check(x)
            x[0,0,0,0]=2
            with self.assertRaises(ValueError):adapter.check(x)
    def test_lifetime_and_duplicate_consumer(self):
        import weakref,gc
        q=four();refs=[];adapter=n.BoundedImageTensor(np,'numpy');old=adapter.check
        def check(x):refs.append(weakref.ref(x));return old(x)
        with patch.object(adapter,'check',side_effect=check):r=n.tensor_graph(np,q['workflow'],tensor=adapter,images=q['images'])
        gc.collect();self.assertTrue(all(ref() is None for ref in refs));self.assertEqual(len(r['outputs']),4)
    def test_shared_gui_and_admission(self):
        lib=ROOT/'Flutter/lib';gui=(lib/'generation_docks.dart').read_text();e=(lib/'environment_embedded_python.dart').read_text();a=(lib/'ai_production.dart').read_text()
        self.assertIn('dimensionLimit:inputEdge450',gui);self.assertIn('標準1024px',gui);self.assertIn('nativeTensor?1024:512',e);self.assertIn("'torch_pixel_graph'].contains(request['op']))&&totalPixels>1024*1024",a)
        self.assertIn('high_resolution_tensor_trial', (A/'native_torch.py').read_text());self.assertIn('high_resolution_tensor_trial', (A/'native_numpy.py').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
