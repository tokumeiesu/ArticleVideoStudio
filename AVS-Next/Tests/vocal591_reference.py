"""Real Python request/owned-engine dispatch test with a mock loopback engine.
No live Hub download, Dart or ONNX execution is claimed."""
import importlib.util, io, json, pathlib, queue, re, tempfile, threading, time, unittest, urllib.parse, wave
from contextlib import contextmanager
from unittest.mock import patch
R=pathlib.Path(__file__).resolve().parents[1]
P=R/'Flutter/assets/environment/aivis_run.py'
spec=importlib.util.spec_from_file_location('hub591_worker',P);w=importlib.util.module_from_spec(spec);spec.loader.exec_module(w)
UUID='a59cb814-0083-4369-8542-f51a29e72af7'
class In:
 def __init__(self):self.q=queue.Queue()
 def readline(self,_):return self.q.get(timeout=5)
class Out(io.StringIO):
 def __init__(self):super().__init__();self.done=threading.Event()
 def flush(self):self.done.set()
class Vocal591(unittest.TestCase):
 def test_uuid_only(self):
  valid={'mode':'hub_install','uuid':UUID};self.assertEqual(w.request(json.dumps(valid)),valid)
  for invalid in ['https://evil.test/x','../bad','00000000-0000-0000-0000-000000000000',UUID.upper(),None]:
   with self.assertRaises(ValueError):w.request(json.dumps({**valid,'uuid':invalid}))
  with self.assertRaises(ValueError):w.request(json.dumps({**valid,'url':'https://evil.test'}))
 def fixture(self,existing=False,wrong=False):
  calls=[];old=[{'name':'default','styles':[{'id':1,'type':'talk'}]}];new={'name':'Hub','styles':[{'id':42,'type':'talk'},{'id':43,'type':'sing'}]};registry=old+[new];file=io.BytesIO()
  with wave.open(file,'wb') as f:f.setparams((1,2,24000,0,'NONE',''));f.writeframes(b'\x10\x01'*240)
  def call(path,body=None,limit=0,timeout=0,post=False,content_type=None):
   calls.append((path,body,post,content_type))
   if path=='/aivm_models':return json.dumps({UUID:{}} if existing else {}).encode()
   if path=='/aivm_models/install':self.assertTrue(post);self.assertEqual(content_type,'application/x-www-form-urlencoded');self.assertEqual(urllib.parse.parse_qs(body.decode()),{'url':[f'https://api.aivis-project.com/v1/aivm-models/{UUID}/download?model_type=AIVMX']});return b''
   if path=='/aivm_models/'+UUID:return json.dumps({'speakers':[{'speaker':new if not wrong else {'styles':[{'id':999}]}}]}).encode()
   if path=='/speakers':return json.dumps(registry).encode()
   if path.startswith('/audio_query?'):self.assertIn('speaker=42',path);return b'{}'
   if path.startswith('/synthesis?'):self.assertIn('speaker=42',path);return file.getvalue()
   raise AssertionError(path)
  @contextmanager
  def session(*args):yield old,call
  inp=In();out=Out();inp.q.put(json.dumps({'mode':'hub_install','uuid':UUID}).encode()+b'\n');errors=[]
  with tempfile.TemporaryDirectory() as td,patch.dict(w.A,{'verified':lambda *_:None,'managed_session':session}):
   job=pathlib.Path(td)
   def run():
    try:w.run(job,'win-x64',job,inp,out)
    except Exception as e:errors.append(e);out.done.set()
   t=threading.Thread(target=run);t.start();self.assertTrue(out.done.wait(3));inp.q.put(b'');t.join(3);self.assertFalse(t.is_alive())
   if wrong:self.assertTrue(errors);self.assertFalse((job/'voices.json').exists());return
   self.assertFalse(errors);self.assertEqual(json.loads((job/'voices.json').read_text()),registry);self.assertIn('OK voices.json',out.getvalue());self.assertEqual(sum(c[0]=='/aivm_models/install' for c in calls),0 if existing else 1)
 def test_new_hub_model(self):self.fixture()
 def test_existing_no_overwrite(self):self.fixture(existing=True)
 def test_wrong_style_rejected(self):self.fixture(wrong=True)
 def test_wiring(self):
  def s(p):return (R/'Flutter/lib'/p).read_text()
  d=s('daw_runtime.dart');m=s('bundled_voice.dart');a=s('environment_voice_execution.dart');hub=s('bundled_aivis_frontend.dart')
  self.assertNotIn('style!=2&&style!=3',a);self.assertNotIn('style!=2&&style!=3',m);self.assertIn('_talkIds433(p.$2).contains(style)',m);self.assertIn('VoicePackCatalog433(query:query',d);self.assertIn('preference:await _tetoPreference591(b.sha)',d);self.assertIn("m['digest']==digest",d);self.assertIn('await _stageWorkers(dir)',d);self.assertIn("engine.execute('hub_install',hubUuid:id)",hub);self.assertIn('parseAivisHub591(raw)',hub);self.assertIn('aivisHubAvailable591',s('speech_docks.dart'));self.assertIn('aivisHubAvailable591',s('environment_setup.dart'))
if __name__=='__main__':unittest.main(verbosity=2)
