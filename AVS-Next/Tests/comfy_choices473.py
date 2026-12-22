"""Actual approved wheel + PyTorch AUDIO with V1 choice and lyric inputs."""
import copy, tempfile, unittest, base64, io, wave, struct
from pathlib import Path
from comfy_audio470 import fixture,MODULE,desktop,g,torch,ImageTensorE11c4b
from comfy_custom_mixed450 import node
CODE='''
import torch
class Source:
 FUNCTION='run';RETURN_TYPES=('STRING',)
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'value':('STRING',)}}
 def run(self,value):return (value,)
class Audio:
 FUNCTION='run';RETURN_TYPES=('AUDIO',)
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'model':(['model-a','model-b'],{'default':'model-b'}),'lyrics':('STRING',{'default':'歌\\n'*200,'multiline':True})},'optional':{'style':(['quiet','loud'],)}}
 def run(self,model,lyrics,style='quiet'):
  assert '\\n' in lyrics
  level=(.25 if model=='model-a' else .5)*(1 if style=='quiet' else 2)
  return ({'waveform':torch.full((1,1,16),level),'sample_rate':8000},)
class Bad(Audio):
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'x':(['a','a'],)}}
NODE_CLASS_MAPPINGS={'Source473':Source,'Audio473':Audio,'Bad473':Bad}
'''
class Choices(unittest.TestCase):
 def test_real_audio(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp);lock=fixture(root,CODE);entries=desktop.lock_entries(lock);tensor=ImageTensorE11c4b(torch,'torch')
   cat=desktop.import_snapshot(dict(op='import_check',module=MODULE,approved=True,catalog466=True,tensor_catalog466=True,audio_catalog470=True),root,entries,lock)['catalog466'];self.assertEqual(cat['skipped'],1)
   fields=cat['nodes'][1]['inputs'];self.assertEqual(fields[0]['choices473'],['model-a','model-b']);self.assertEqual(fields[0]['default'],'model-b');self.assertTrue(fields[1]['multiline473']);self.assertEqual(len(fields[1]['default']),400)
   wf={'m':node('Source473',value='model-a'),'a':node('Audio473',model=['m',0],lyrics='歌\n'*1000),'s':node('SaveAudio',audio=['a',0],filename_prefix='choice')}
   q=dict(op='custom_execute',approved=True,module=MODULE,workflow=wf)
   for choice,style,expected in [('model-a',None,8192),('model-b','quiet',16384),('model-b','loud',32767)]:
    wf['m']['inputs']['value']=choice
    if style is not None:wf['a']['inputs']['style']=style
    out=g.execute_custom(q,root,entries,tensor=tensor)['outputs'][0]
    with wave.open(io.BytesIO(base64.b64decode(out['wav']))) as w:self.assertEqual(w.readframes(16),struct.pack('<h',expected)*16)
   for field,value in [('model','not-installed'),('model',42),('style','bad'),('lyrics','a'*4097)]:
    bad=copy.deepcopy(q);bad['workflow']['a']['inputs'][field]=value
    if field=='model':del bad['workflow']['m']
    with self.subTest(field=field,value=str(value)[:20]),self.assertRaises(ValueError):g.execute_custom(bad,root,entries,tensor=tensor)
 def test_schema(self):
  for s in [([],),(['a','a'],),(['a'],{'default':'b'}),([2],),(['x\n'],),(['x'*257],),([str(i) for i in range(129)],)]:
   with self.subTest(s=str(s)[:40]),self.assertRaises(ValueError):g.combo473(s)
  self.assertEqual(g.combo473((['a','b'],))[:2],(['a','b'],'a'))
 def test_gui_source(self):
  root=Path(__file__).resolve().parents[1]/'Flutter/lib';s=(root/'workflow_canvas435.dart').read_text();d=(root/'generation_docks.dart').read_text()
  for token in ['_choiceEditor473','choices473','multiline473','TextInputType.multiline','現在の値は一覧にありません']:self.assertIn(token,s)
  self.assertIn('型情報のみ更新',d)
if __name__=='__main__':unittest.main()
