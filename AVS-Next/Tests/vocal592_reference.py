"""Execute native-song Python worker against a fake CORE, not real inference."""
import io,json,pathlib,random,runpy,sys,tempfile,types,unittest,wave,zipfile,hashlib
from unittest.mock import patch
R=pathlib.Path(__file__).resolve().parents[1]
W=runpy.run_path(str(R/'Flutter/assets/environment/voice_worker.py'))
def request():
 return {'schema':2,'lines':[{'styleId':3000,'text':'あ'},{'styleId':3000,'text':'い'}],'notes':[{'start':0,'length':480,'midi':60,'intensity':80},{'start':720,'length':480,'midi':64,'intensity':100}],'scoreTicks':1440,'speed':1,'pitch':0,'intonation':1,'volume':1,'gapMs':0}
class TestNativeSong592(unittest.TestCase):
 def test_frames(self):
  rng=random.Random(592)
  for _ in range(1000):
   d=request();a=rng.randrange(500);b=a+rng.randrange(39,900);c=b+rng.randrange(400);e=c+rng.randrange(39,900);d['notes'][0].update(start=a,length=b-a);d['notes'][1].update(start=c,length=e-c);d['scoreTicks']=e+200
   f=W['native_frames592'](d);self.assertEqual(sum(x[0] for x in f),30+(d['scoreTicks']*25+128)//256);self.assertEqual(f[0],(15,'',None));self.assertTrue(all(x[0]>0 for x in f))
 def test_native_worker(self):
  with tempfile.TemporaryDirectory() as td:
   root=pathlib.Path(td);job=root/'job';job.mkdir();runtime=root/'runtime';v=runtime/'voicevox';v.mkdir(parents=True);(v/'dict').mkdir();(v/'onnx').write_bytes(b'test')
   packs=[]
   for i,styles in enumerate([[{'id':3000,'name':'歌唱','type':'frame_decode'}],[{'id':6000,'name':'教師','type':'singing_teacher'}],[{'id':9000,'name':'歌唱','type':'sing'}]]):
    p=v/f'{i}.vvm';rows=[{'name':f'歌手{i}','styles':styles}]
    with zipfile.ZipFile(p,'w') as z:z.writestr('metas.json',json.dumps(rows))
    packs.append((p,hashlib.sha256(p.read_bytes()).hexdigest(),[],set(),'test'))
   (v/'manifest.json').write_text(json.dumps({'schema':1,'onnxruntime':'onnx','dictionary':'dict','models':[{'file':'0.vvm','sha256':packs[0][1],'styles':[2],'credit':'test','license':'test'}]}))
   registry=W['singing_registry592'](packs);self.assertEqual([(x['id'],x['teacher']) for x in W['singing_choices592'](registry)],[(3000,6000),(9000,9000)])
   core=types.ModuleType('voicevox_core');blocking=types.ModuleType('voicevox_core.blocking');calls=[]
   class Note:
    def __init__(self,n,lyric,key=None):self.n=n;self.lyric=lyric;self.key=key
   class Score:
    def __init__(self,notes):self.notes=notes
   class Model:
    @classmethod
    def open(cls,p):calls.append(('model',p));return cls()
    def __enter__(self):return self
    def __exit__(self,*_):pass
   class Synth:
    def __init__(self,*a,**kw):pass
    def load_voice_model(self,m):pass
    def create_sing_frame_audio_query(self,score,style):calls.append(('teacher',style));return score
    def frame_synthesis(self,query,style):
     calls.append(('singer',style));f=io.BytesIO()
     with wave.open(f,'wb') as w:w.setparams((1,2,24000,0,'NONE',''));w.writeframes(b'\x10\x01'*(sum(n.n for n in query.notes)*256))
     return f.getvalue()
   core.Note=Note;core.Score=Score;blocking.Onnxruntime=types.SimpleNamespace(load_once=lambda **_:None);blocking.OpenJtalk=lambda *_:None;blocking.Synthesizer=Synth;blocking.VoiceModelFile=Model
   d=request();(job/'request.json').write_text(json.dumps(d))
   with patch.dict(sys.modules,{'voicevox_core':core,'voicevox_core.blocking':blocking}):W['native_song592'](runtime,job,packs)
   self.assertIn(('teacher',6000),calls);self.assertIn(('singer',3000),calls);self.assertEqual(sum(c[0]=='model' for c in calls),2)
   with wave.open(str(job/'dialogue.wav'),'rb') as w:pcm=w.readframes(w.getnframes());self.assertEqual(w.getnframes(),1440*25)
   self.assertEqual(pcm[480*50:720*50],bytes(240*50));self.assertTrue(any(pcm[:480*50]));self.assertEqual(pcm[1200*50:],bytes(240*50))
   packs[0][0].write_bytes(packs[0][0].read_bytes()+b'changed')
   with patch.dict(sys.modules,{'voicevox_core':core,'voicevox_core.blocking':blocking}),self.assertRaisesRegex(ValueError,'hash mismatch'):W['native_song592'](runtime,job,packs)
 def test_wiring(self):
  def s(p):return (R/p).read_text()
  c=s('Core/avs_core/src/lib.rs');d=s('Flutter/lib/daw_runtime.dart');q=s('Flutter/lib/vocal_queue586.dart');m=s('Flutter/lib/midi_docks.dart');e=s('Flutter/lib/environment_voice_execution.dart');w=s('Flutter/assets/environment/voice_run.py')
  self.assertIn('Command::SetMidiVoiceModel592',c);self.assertIn('"midi_voice_provider","midi_voice_model592","midi_daw_settings"',c);self.assertIn('asset_meta(&mut a).remove(daw_freeze::KEY);asset_meta(&mut a).remove("midi_voice_model592")',c);self.assertIn('vocal provider mismatch',c)
  self.assertIn('configureClipVocal592',m);self.assertIn('persist592:false',d);self.assertIn('tetoClipConfig592',d);self.assertIn('model:jsonEncode',q);self.assertIn('native592:v.native592',d);self.assertIn("native592?'singing_score':'synthesize'",e);self.assertIn("worker['native_song592']",w)
if __name__=='__main__':unittest.main(verbosity=2)
