"""Run actual NumPy/PyTorch standard resize graph; not a product/SDK build."""
import random,unittest
from unittest.mock import patch
from pathlib import Path
from comfy_resize448 import graph,node,read,g
import native_numpy as n
import native_torch as t
import numpy as np
import torch
torch.set_num_threads(2)

class TensorResize449(unittest.TestCase):
 def test_real_float_resampling(self):
    rng=random.Random(449);count=0
    for method in ('nearest-exact','bilinear'):
      for crop in ('disabled','center'):
       for _ in range(60):
        w,h,nw,nh=[rng.randint(1,29) for _ in range(4)];p=graph(method,nw,nh,crop)
        try:geo=g._scale_geometry448(w,h,p['r']['inputs'],'ImageScale')
        except ValueError:continue
        x=np.array([rng.random() for _ in range(w*h*3)],dtype=np.float32).reshape(1,h,w,3)
        a=n.resize_tensor449(n.BoundedImageTensor(np,'numpy'),x,geo)
        b=n.resize_tensor449(n.BoundedImageTensor(torch,'torch'),torch.from_numpy(x),geo).numpy()
        np.testing.assert_allclose(a,b,atol=2e-6,rtol=0);self.assertEqual(a.shape,(1,nh,nw,3));count+=1
    print('native float32 NumPy vs torch:',count)
 def test_nearest_integer_tie(self):
    x=np.broadcast_to(np.arange(14,dtype=np.float32).reshape(1,1,14,1)/13,(1,1,14,3)).copy()
    geo=(23,1,0,0,14,1,"nearest-exact")
    for m,backend,img in ((np,"numpy",x),(torch,"torch",torch.from_numpy(x))):
      out=n.resize_tensor449(n.BoundedImageTensor(m,backend),img,geo)
      self.assertAlmostEqual(float(out[0,0,11,0]),7/13,places=6)
 def test_graph_chain_and_branches(self):
    p=graph('bilinear',7,3);p['by']=node('ImageScaleBy',image=['r',0],upscale_method='bilinear',scale_by=2.0);p['inv']=node('ImageInvert',image=['by',0]);p['s']['inputs']['images']=['inv',0];p['s2']=node('SaveImage',images=['r',0],filename_prefix='fractional')
    raw=bytes.fromhex('000000ffffff');images={'a':dict(width=2,height=1,rgb_hex=raw.hex())}
    a=n.tensor_graph(np,p,images=images);b=n.tensor_graph(torch,p,'torch',images=images)
    for result in (a,b):
      self.assertTrue(result['resize_tensor_verified449']);self.assertTrue(result['resize_selected_input449']);self.assertEqual(result['resize_tensor_device449'],'cpu');self.assertEqual(len(result['outputs']),2)
    for lhs,rhs in zip(a['outputs'],b['outputs']):
      size,pixels=read(lhs);size2,pixels2=read(rhs);self.assertEqual(size,size2);self.assertLessEqual(max(abs(x-y) for x,y in zip(pixels,pixels2)),1)
    # Explicit fractional precision check: 1/4 remains 0.25, not 64/255.
    x=np.array([0,0,0,1,1,1],dtype=np.float32).reshape(1,1,2,3);y=n.resize_tensor449(n.BoundedImageTensor(np,'numpy'),x,(4,1,0,0,2,1,'bilinear'));self.assertEqual(float(y[0,0,1,0]),.25)
    self.assertNotAlmostEqual(float(y[0,0,1,0]),64/255,places=4)
    p={'a':node('EmptyImage',width=4,height=2,batch_size=1,color=0x123456),'r':node('ImageScaleBy',image=['a',0],upscale_method='nearest-exact',scale_by=2),'s':node('SaveImage',images=['r',0],filename_prefix='solid')}
    for m,backend in ((np,'numpy'),(torch,'torch')):
      result=n.tensor_graph(m,p,backend);self.assertFalse(result['resize_selected_input449']);self.assertEqual(read(result['outputs'][0]),((8,4),bytes.fromhex('123456')*32))
 def test_preflight_before_native_allocation(self):
    images={'a':dict(width=2,height=1,rgb_hex='000000ffffff')};p=graph(w=1024,h=1024);p['s2']=node('SaveImage',images=['r',0],filename_prefix='two')
    with patch.object(n,'resize_probe449',side_effect=AssertionError('must not allocate')):
      for bad in (p,graph('lanczos'),graph(w=1025)):
        with self.assertRaises(ValueError):n.tensor_graph(np,bad,images=images)
    with self.assertRaises(ValueError):n.standard_tensor_plan(graph(w=129),images,limit=128)
    with self.assertRaises(ValueError):n.standard_tensor_plan(graph(),{})
    with self.assertRaises(ValueError):n.standard_tensor_plan(graph())
 def test_dispatch_receipts(self):
    q=graph();i={'a':dict(width=2,height=1,rgb_hex='000000ffffff')};root=Path('/unused');req=dict(op='numpy_pixel_graph',workflow=q,images=i,descriptor={'test':True},approved=True)
    with patch.object(n,'validate_descriptor',side_effect=lambda d:d),patch.object(n,'record',return_value=req['descriptor']),patch.object(n,'cached',return_value=b'wheel'),patch.object(n,'run_numpy',side_effect=lambda *a,**kw:n.tensor_graph(np,a[2],images=kw['images'])):
      self.assertTrue(n.dispatch(req,root,None,None,None)['resize_tensor_verified449'])
      with self.assertRaises(ValueError):n.dispatch(dict(req,approved=False),root,None,None,None)
    req=dict(op='torch_pixel_graph',workflow=q,images=i,lock={'test':True},approved=True,device='cpu')
    with patch.object(t,'abi',return_value='linux-x64-cp312'),patch.object(t,'lock_check'),patch.object(t,'record',return_value=req['lock']),patch.object(t,'execute',side_effect=lambda *a,**kw:n.tensor_graph(torch,a[1],'torch',images=kw['images'])):
      self.assertTrue(t.dispatch(req,root,None)['resize_tensor_verified449'])
      with self.assertRaises(ValueError):t.dispatch(dict(req,images=None),root,None)
 @unittest.skipUnless(torch.backends.mps.is_available(),'actual MPS unavailable')
 def test_mps(self):
    adapter=t.DeviceImageTensor(torch,'mps',1024);self.assertTrue(n.resize_probe449(adapter))
    i={'a':dict(width=2,height=1,rgb_hex='000000ffffff')};result=n.tensor_graph(torch,graph(),'torch',tensor=adapter,images=i);self.assertEqual(result['resize_tensor_device449'],'mps')

if __name__=='__main__':unittest.main(verbosity=2)
