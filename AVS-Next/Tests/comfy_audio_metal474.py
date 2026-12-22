"""Actual CPU graph, guarded Metal dispatch and optional real Apple MPS.
The model is a test linear layer, not ACE-Step or a music model.
"""
import hashlib,json,os,struct,sys,tempfile,unittest,wave
from pathlib import Path
from unittest.mock import patch
from comfy_audio_handles472 import CODE,request,fixture,MODULE,desktop,g,torch,ImageTensorE11c4b
import native_torch as nt

class AudioMetal(unittest.TestCase):
 def test_cpu_and_requested_device_receipt(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp);entries=desktop.lock_entries(fixture(root,CODE));q=request()
   p=g.execute_custom(dict(q,op='custom_plan',device='mps'),root,entries,plan_versions={'torch':torch.__version__});self.assertFalse(p['executed']);self.assertEqual(p['audio_requested_device474'],'mps')
   cpu=ImageTensorE11c4b(torch,'torch');out=g.execute_custom(q,root,entries,tensor=cpu);self.assertEqual(out['audio_device474'],'cpu');self.assertEqual(out['audio_requested_device474'],'cpu')
   with self.assertRaisesRegex(ValueError,'AUDIO device receipt mismatch'):g.execute_custom(dict(q,device='mps'),root,entries,tensor=cpu)
   with self.assertRaises(ValueError):g.execute_custom(dict(q,op='custom_plan',device='mps'),root,entries,plan_versions={'numpy':'1.0'})
   mps=nt.DeviceImageTensor(torch,'mps')
   with self.assertRaises(ValueError):g.checked_audio470({'waveform':torch.zeros(1,1,4),'sample_rate':8000},mps)
   with self.assertRaises(ValueError):g.audio_handle472('LATENT',{'samples':torch.zeros(1,4)},mps)
 def test_approval_platform_and_no_retry(self):
  with tempfile.TemporaryDirectory() as tmp:
   base=Path(tmp);desc={'packages':[{'name':'torch','version':torch.__version__}]};key=hashlib.sha256(json.dumps(desc,sort_keys=True,separators=(',',':')).encode()).hexdigest();root=base/'torch-wheel-cache-v1'/key;root.mkdir(parents=True);lock=fixture(root,CODE)
   q=dict(request(),op='torch_custom_plan',descriptor=desc,device='mps',audio_file471=True)
   with patch.object(nt,'record',return_value=desc),patch.object(nt,'abi',return_value='linux-x64-cp312'),patch.object(nt,'execute') as run:
    with self.assertRaisesRegex(ValueError,'Apple Silicon'):desktop.torch_custom(q,base)
    run.assert_not_called()
   with patch.object(nt,'record',return_value=desc),patch.object(nt,'abi',return_value='osx-arm64-cp312'),patch.object(nt,'execute',side_effect=ValueError('MPS unavailable')) as run:
    p=desktop.torch_custom(q,base);self.assertEqual(p['audio_requested_device474'],'mps');run.assert_not_called()
    r=dict(q,op='torch_custom_execute',lock=lock,approved=True)
    with self.assertRaises(ValueError):desktop.torch_custom(dict(r,approved=False),base)
    run.assert_not_called()
    with self.assertRaisesRegex(ValueError,'MPS unavailable'):desktop.torch_custom(r,base)
    self.assertEqual(run.call_count,1);self.assertTrue(run.call_args.kwargs['allow_audio_custom_mps474']);self.assertEqual(run.call_args.kwargs['device'],'mps')
  with self.assertRaises(ValueError):nt.execute(Path('/unused'),custom=lambda _:None,device='mps',allow_audio_custom_mps474=True,allow_mixed_custom_mps453=True)
 @unittest.skipUnless(sys.platform=='darwin' and nt.platform.machine().lower()=='arm64' and torch.backends.mps.is_available(),'actual MPS unavailable')
 def test_actual_mps_model_audio_and_wav(self):
  nt.verify_device(torch,'mps')
  code=CODE.replace('torch.nn.Linear(1,1,bias=False)','torch.nn.Linear(1,1,bias=False,device="mps")').replace('torch.full((1,16,1),.5,dtype=', 'torch.full((1,16,1),.5,device="mps",dtype=')
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp);entries=desktop.lock_entries(fixture(root,code));q=dict(request(),device='mps',audio_file471=True);prev=Path.cwd()
   try:
    os.chdir(root)
    with torch.inference_mode():out=g.execute_custom(q,root,entries,tensor=nt.DeviceImageTensor(torch,'mps'));torch.mps.synchronize()
    self.assertEqual(out['audio_device474'],'mps');o=out['outputs'][0]
    with wave.open(o['wav_file471'],'rb') as w:self.assertEqual(w.readframes(16),struct.pack('<h',8192)*16)
    (root/o['wav_file471']).unlink();entries=desktop.lock_entries(fixture(root,code.replace("latent['samples'].transpose(1,2).contiguous()","latent['samples'].transpose(1,2).contiguous().cpu()")))
    with self.assertRaises(ValueError):g.execute_custom(q,root,entries,tensor=nt.DeviceImageTensor(torch,'mps'))
    self.assertFalse((root/'avs-audio471.wav').exists())
   finally:os.chdir(prev)
 def test_gui_receipt_connections(self):
  lib=Path(__file__).resolve().parents[1]/'Flutter/lib';s=(lib/'environment_embedded_python.dart').read_text();self.assertIn('(mixed453||audio470)&&privateTorchMetalSupported',s);self.assertIn("plan['audio_requested_device474']!=device453",s)
  s=(lib/'ai_production.dart').read_text();self.assertIn("result['audio_device474']!=(request['device']??'cpu')",s);self.assertIn('Metal AUDIO実演算検査不一致',s)
if __name__=='__main__':unittest.main(verbosity=2)
