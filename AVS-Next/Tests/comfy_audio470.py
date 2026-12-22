"""Actual torch CPU waveform graph via approved fixture wheel, not music-model inference."""
import base64,copy,hashlib,io,json,struct,sys,tempfile,unittest,wave
from pathlib import Path
from unittest.mock import patch
from comfy_custom_mixed450 import fixture,MODULE,desktop,g,node,torch,nt,ImageTensorE11c4b
CODE='''
import torch
class Source:
 FUNCTION='run';RETURN_TYPES=('AUDIO',)
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'rate':('INT',),'frames':('INT',),'channels':('INT',),'mode':('STRING',)}}
 def run(self,rate,frames,channels,mode):
  w=torch.ones((1,channels,frames),dtype=torch.float32)*.5
  if channels==2:w[:,1,:]=-.5
  if mode=='nan':w[0,0,0]=float('nan')
  if mode=='dtype':w=w.double()
  if mode=='batch':w=w.repeat(2,1,1)
  return ({'waveform':w,'sample_rate':rate},)
class Gain:
 FUNCTION='run';RETURN_TYPES=('AUDIO',)
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'audio':('AUDIO',),'gain':('FLOAT',)}}
 def run(self,audio,gain):
  audio['waveform']*=gain
  return (audio,)
NODE_CLASS_MAPPINGS={'Audio470':Source,'Gain470':Gain}
'''
def request():return dict(op='custom_plan',module=MODULE,workflow={'a':node('Audio470',rate=24000,frames=24000,channels=2,mode='ok'),'g':node('Gain470',audio=['a',0],gain=.5),'s':node('SaveAudio',audio=['g',0],filename_prefix='音声')})
class Audio(unittest.TestCase):
 def test_wav_pcm(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp);lock=fixture(root,CODE);entries=desktop.lock_entries(lock);q=request()
   p=g.execute_custom(q,root,entries,plan_versions={'torch':torch.__version__});self.assertTrue(p['audio_contract470']);self.assertFalse(p['executed']);self.assertNotIn(MODULE,sys.modules)
   for rate,frames,ch in [(8000,1,1),(24000,24000,2),(48000,720000,2)]:
    q['workflow']['a']['inputs'].update(rate=rate,frames=frames,channels=ch)
    out=g.execute_custom(dict(q,op='custom_execute',approved=True),root,entries,tensor=ImageTensorE11c4b(torch,'torch'))
    self.assertTrue(out['audio_executed470']);self.assertLess(len(json.dumps(out)),5242880);o=out['outputs'][0]
    with wave.open(io.BytesIO(base64.b64decode(o['wav']))) as w:
     self.assertEqual((w.getframerate(),w.getnframes(),w.getnchannels(),w.getsampwidth()),(rate,frames,ch,2));self.assertEqual(w.readframes(frames),struct.pack('<h',8192)*(frames) if ch==1 else struct.pack('<hh',8192,-8192)*frames)
 def test_rejections(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp);lock=fixture(root,CODE);entries=desktop.lock_entries(lock);tensor=ImageTensorE11c4b(torch,'torch')
   for case in ('nan','dtype','batch','rate','length','channels','unused','multi','image','noapprove','numpy','port','mps'):
    q=request();q.update(op='custom_execute',approved=True);a=q['workflow']['a']['inputs'];gph=q['workflow'];t=tensor
    if case in ('nan','dtype','batch'):a['mode']=case
    elif case=='rate':a['rate']=96000
    elif case=='length':a['frames']=a['rate']*15+1
    elif case=='channels':a['channels']=3
    elif case=='unused':gph['u']=copy.deepcopy(gph['a'])
    elif case=='multi':gph['s2']=copy.deepcopy(gph['s'])
    elif case=='image':gph['a']=node('EmptyImage',width=1,height=1,batch_size=1,color=0)
    elif case=='noapprove':q['approved']=False
    elif case=='numpy':t=None
    elif case=='port':gph['s']['inputs']['audio']=['g',1]
    elif case=='mps':q['device']='mps'
    with self.subTest(case=case),self.assertRaises(ValueError):g.execute_custom(q,root,entries,tensor=t)
 def test_approved_dispatch_and_catalog(self):
  with tempfile.TemporaryDirectory() as tmp:
   base=Path(tmp);desc={'packages':[{'name':'torch','version':torch.__version__}]};key=hashlib.sha256(json.dumps(desc,sort_keys=True,separators=(',',':')).encode()).hexdigest();root=base/'torch-wheel-cache-v1'/key;root.mkdir(parents=True);lock=fixture(root,CODE);q=request();q.update(op='torch_custom_plan',descriptor=desc)
   with patch.object(nt,'record',return_value=desc),patch.object(nt,'execute',side_effect=lambda *a,custom=None,**kw:custom(torch)):
    plan=desktop.torch_custom(q,base);self.assertFalse(plan['executed']);self.assertTrue(plan['audio_contract470'])
    with self.assertRaises(ValueError):desktop.torch_custom(dict(q,op='torch_custom_execute',lock=lock),base)
    self.assertTrue(desktop.torch_custom(dict(q,op='torch_custom_execute',lock=lock,approved=True),base)['audio_executed470'])
    cat=desktop.torch_custom(dict(op='torch_import_check',descriptor=desc,module=MODULE,lock=lock,approved=True,catalog466=True),base)['catalog466'];self.assertEqual(cat['nodes'][0]['outputs'],['AUDIO']);self.assertEqual(cat['nodes'][1]['inputs'][0]['kind'],'AUDIO')
   (root/(lock['packages'][0]['sha256']+'.whl')).write_bytes(b'bad')
   with patch.object(nt,'record',return_value=desc),self.assertRaises(ValueError):desktop.torch_custom(q,base)
 def test_source_connections(self):
  root=Path(__file__).resolve().parents[1];lib=root/'Flutter/lib'
  for file,tokens in {'generation_analysis.dart':['AUDIO WAVヘッダー不一致','frames*channels*2'],'ai_production.dart':['audio_executed470','GeneratedAudio470.checked','generatedAudio470=List.unmodifiable([audio])'],'generation_docks.dart':['GeneratedAudioPreview470','Draggable<GeneratedAudioDrag470>','if(widget.graphMode)for(final audio'],'workflow_canvas435.dart':["'SaveAudio':{'audio':null","'audio':'AUDIO'"],'main.dart':['add_generated_audio470','GeneratedAudioDrag470','registerGeneratedAudio470:registerGeneratedAudio470'],'generated_audio_preview470.dart':['setBufferStream','disposeSource']}.items():
   for token in tokens:self.assertIn(token,(lib/file).read_text())
  self.assertIn('Command::AddGeneratedAudio470',(root/'Core/avs_core/src/lib.rs').read_text())
if __name__=='__main__':unittest.main()
