"""Actual torch module and latent tensor passed between approved custom nodes.
A small deterministic linear layer fixture, not a music model or full ComfyUI.
"""
import base64, copy, io, struct, tempfile, unittest, wave
from pathlib import Path
from comfy_audio470 import fixture,MODULE,desktop,g,torch,ImageTensorE11c4b
from comfy_custom_mixed450 import node
CODE='''
import torch
class Load:
 FUNCTION='run';RETURN_TYPES=('MODEL','CLIP','VAE','CONDITIONING')
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'mode':('STRING',)}}
 def run(self,mode):
  model=torch.nn.Linear(1,1,bias=False)
  with torch.no_grad():model.weight.fill_(.5)
  return (None if mode=='bad_model' else model,object(),object(),[])
class Encode:
 FUNCTION='run';RETURN_TYPES=('LATENT',)
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'clip':('CLIP',),'conditioning':('CONDITIONING',),'mode':('STRING',)}}
 def run(self,clip,conditioning,mode):
  return ({'samples':torch.full((1,16,1),.5,dtype=torch.int32 if mode=='bad_latent' else torch.float32)},)
class Sample:
 FUNCTION='run';RETURN_TYPES=('LATENT',)
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'model':('MODEL',),'latent':('LATENT',)}}
 def run(self,model,latent):
  with torch.no_grad():return ({'samples':model(latent['samples'])},)
class Decode:
 FUNCTION='run';RETURN_TYPES=('AUDIO',)
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'vae':('VAE',),'latent':('LATENT',)}}
 def run(self,vae,latent):return ({'waveform':latent['samples'].transpose(1,2).contiguous(),'sample_rate':8000},)
NODE_CLASS_MAPPINGS={'Load472':Load,'Encode472':Encode,'Sample472':Sample,'Decode472':Decode}
'''
def request():return dict(op='custom_execute',approved=True,module=MODULE,workflow={'m':node('Load472',mode='ok'),'e':node('Encode472',clip=['m',1],conditioning=['m',3],mode='ok'),'n':node('Sample472',model=['m',0],latent=['e',0]),'d':node('Decode472',vae=['m',2],latent=['n',0]),'s':node('SaveAudio',audio=['d',0],filename_prefix='handles')})
class Handles(unittest.TestCase):
 def test_actual_model_and_catalog(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp);lock=fixture(root,CODE);entries=desktop.lock_entries(lock);tensor=ImageTensorE11c4b(torch,'torch');q=request()
   plan=g.execute_custom(dict(q,op='custom_plan'),root,entries,plan_versions={'torch':torch.__version__});self.assertFalse(plan['executed'])
   cat=desktop.import_snapshot(dict(op='import_check',module=MODULE,approved=True,catalog466=True,tensor_catalog466=True,audio_catalog470=True),root,entries,lock)['catalog466'];self.assertEqual(cat['skipped'],0);self.assertEqual(cat['nodes'][0]['outputs'],['MODEL','CLIP','VAE','CONDITIONING']);self.assertIsNone(cat['nodes'][2]['inputs'][0]['default'])
   cat=desktop.import_snapshot(dict(op='import_check',module=MODULE,approved=True,catalog466=True,tensor_catalog466=True,audio_catalog470=False),root,entries,lock)['catalog466'];self.assertEqual(cat['skipped'],4)
   result=g.execute_custom(q,root,entries,tensor=tensor);self.assertTrue(result['audio_executed470']);self.assertNotIn('LATENT',str(result['outputs']))
   with wave.open(io.BytesIO(base64.b64decode(result['outputs'][0]['wav']))) as w:self.assertEqual(w.readframes(16),struct.pack('<h',8192)*16)
 def test_invalid_handle_connections(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp);entries=desktop.lock_entries(fixture(root,CODE));tensor=ImageTensorE11c4b(torch,'torch')
   for case in ('wrong_type','literal','bad_model','bad_latent','wrong_sink','no_approval','wrong_conditioning','wrong_vae'):
    q=request();wf=q['workflow']
    if case=='wrong_type':wf['n']['inputs']['model']=['m',1]
    if case=='literal':wf['n']['inputs']['model']='fake'
    if case=='bad_model':wf['m']['inputs']['mode']='bad_model'
    if case=='bad_latent':wf['e']['inputs']['mode']='bad_latent'
    if case=='wrong_sink':wf['s']['inputs']['audio']=['n',0];del wf['d']
    if case=='no_approval':q['approved']=False
    if case=='wrong_conditioning':wf['e']['inputs']['conditioning']=['m',2]
    if case=='wrong_vae':wf['d']['inputs']['vae']=['m',1]
    with self.subTest(case=case),self.assertRaises(ValueError):g.execute_custom(q,root,entries,tensor=tensor)
 def test_gui_source(self):
  s=(Path(__file__).resolve().parents[1]/'Flutter/lib/workflow_canvas435.dart').read_text();self.assertIn("_handleKinds472={'MODEL','CLIP','VAE','CONDITIONING','LATENT'}",s);self.assertIn('_handleKinds472.contains(kind)',s)
if __name__=='__main__':unittest.main()
