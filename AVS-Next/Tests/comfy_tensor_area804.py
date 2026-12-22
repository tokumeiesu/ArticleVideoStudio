"""Actual NumPy and Torch tensors, approved local custom fixture, and PNG."""
from pathlib import Path
from tempfile import TemporaryDirectory
import random,unittest
from comfy_resize448 import g,node,read,graph,desktop
from comfy_custom_mixed450 import fixture,MODULE
from avs_dependencies_e11c import ImageTensorE11c4b
import native_numpy as n
import numpy as np
import torch

torch.set_num_threads(2)

class Area804(unittest.TestCase):
 def test_float32_matches_actual_pytorch_without_quantization(self):
    rng=random.Random(804)
    for i in range(90):
     w,h,nw,nh=(rng.randrange(1,33) for _ in range(4))
     raw=np.array([rng.random() for _ in range(w*h*3)],dtype=np.float32).reshape(1,h,w,3)
     x=rng.randrange((w+1)//2);y=rng.randrange((h+1)//2);cw=w-2*x;ch=h-2*y
     geo=(nw,nh,x,y,cw,ch,'area')
     original=torch.from_numpy(raw[:,y:y+ch,x:x+cw,:]).permute(0,3,1,2)
     expected=torch.nn.functional.interpolate(original,size=(nh,nw),mode='area').permute(0,2,3,1).numpy()
     a=n.resize_tensor449(n.BoundedImageTensor(np,'numpy'),raw,geo)
     b=n.resize_tensor449(n.BoundedImageTensor(torch,'torch'),torch.from_numpy(raw),geo)
     self.assertEqual(a.dtype,np.float32);self.assertEqual(b.dtype,torch.float32)
     np.testing.assert_allclose(a,expected,rtol=0,atol=2e-6,err_msg=f'case {i}')
     np.testing.assert_array_equal(b.numpy(),expected)
    image=np.broadcast_to(np.array([.13,.72,.91],dtype=np.float32).reshape(1,1,3,1),(1,1,3,3)).copy()
    a=n.resize_tensor449(n.BoundedImageTensor(np,'numpy'),image,(2,1,0,0,3,1,'area'))
    self.assertAlmostEqual(float(a[0,0,0,0]),.425,places=6)
    self.assertNotAlmostEqual(float(a[0,0,0,0]),108/255,places=4)
 def test_production_standard_and_approved_mixed_png(self):
    p=graph('area',2,1)
    images={'a':dict(width=3,height=1,rgb_hex='000000808080ffffff')}
    expected=bytes([64,64,64,192,192,192])
    for m,name in ((np,'numpy'),(torch,'torch')):
     result=n.tensor_graph(m,p,name,images=images)
     self.assertEqual(result['resize_tensor_device449'],'cpu')
     self.assertEqual(read(result['outputs'][0]),((2,1),expected))
    p['c']=node('AVSHalf450',image=['r',0]);p['s']['inputs']['images']=['c',0]
    with TemporaryDirectory() as d:
     root=Path(d);entries=desktop.lock_entries(fixture(root))
     for m,name in ((np,'numpy'),(torch,'torch')):
      req=dict(op='custom_execute',module=MODULE,workflow=p,images=images,approved=True)
      result=g.execute_custom(req,root,entries,tensor=ImageTensorE11c4b(m,name))
      self.assertEqual(result['mixed_image_device450'],'cpu')
      self.assertEqual(read(result['outputs'][0]),((2,1),bytes([32,32,32,96,96,96])))
 @unittest.skipUnless(torch.backends.mps.is_available(),'Metal hardware unavailable')
 def test_mps_does_not_switch_device(self):
    import native_torch as t
    native=t.DeviceImageTensor(torch,'mps',128)
    self.assertTrue(n.resize_probe449(native,area=True))
    values=torch.tensor([0.,.75,1.],device='mps').view(1,1,3,1).expand(-1,-1,-1,3)
    out=n.resize_tensor449(native,values,(2,1,0,0,3,1,'area'))
    self.assertEqual(out.device.type,'mps')
if __name__=='__main__':unittest.main(verbosity=2)
