"""Actual Whisper acquisition/repair with fixture HTTPS; mobile source wiring only."""
import hashlib, io, pathlib, runpy, tempfile, threading, unittest, urllib.error, ssl
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
W=runpy.run_path(str(ROOT/'Flutter/assets/environment/whisper_job.py'));G=W['fetch_model'].__globals__
class Stop(threading.Event):
 def __init__(self):super().__init__();self.delays=[]
 def wait(self,seconds):self.delays.append(seconds);return self.is_set()
class Response(io.BytesIO):
 def __init__(self,body,status,headers):super().__init__(body);self.status=status;self.headers=headers
class Recovery(unittest.TestCase):
 def setUp(self):
  d=tempfile.TemporaryDirectory();self.addCleanup(d.cleanup);self.root=pathlib.Path(d.name);self.data=b'whisper fixture'+bytes(range(251))*10;self.stop=Stop();self.size=len(self.data);self.sha=hashlib.sha256(self.data).hexdigest();self.path=self.root/(self.sha+'.bin');self.part=self.path.with_suffix('.bin.part');self.patch=patch.dict(W['MODELS'],{'tiny':(self.size,self.sha)});self.patch.start();self.addCleanup(self.patch.stop)
 def fetch(self):return W['fetch_model'](self.root,'tiny',self.stop)
 def test_verified_replacement_offline(self):
  self.path.write_bytes(b'broken');self.part.write_bytes(self.data)
  with patch('urllib.request.build_opener',side_effect=AssertionError('offline')):self.assertEqual(self.fetch(),self.path)
  self.assertEqual(self.path.read_bytes(),self.data);self.assertEqual(next(self.root.glob('*.corrupt-*')).read_bytes(),b'broken');self.assertFalse(self.part.exists())
 def test_invalid_replacement_keeps_old(self):
  self.path.write_bytes(b'broken');self.part.write_bytes(b'z'*self.size)
  with self.assertRaisesRegex(ValueError,'SHA-256'):self.fetch()
  self.assertEqual(self.path.read_bytes(),b'broken');self.assertFalse(self.part.exists());self.assertFalse(list(self.root.glob('*.corrupt-*')));self.assertEqual(self.stop.delays,[])
 def test_rename_failure_restores_old(self):
  self.path.write_bytes(b'broken');self.part.write_bytes(self.data);real=pathlib.Path.replace
  def replace(src,dst):
   if src==self.part:raise PermissionError('locked')
   return real(src,dst)
  with patch.object(pathlib.Path,'replace',replace),self.assertRaises(PermissionError):self.fetch()
  self.assertEqual(self.path.read_bytes(),b'broken');self.assertEqual(self.part.read_bytes(),self.data);self.assertEqual(self.stop.delays,[])
 def test_resume_after_short_response_and_http503(self):
  self.path.write_bytes(b'broken');self.part.write_bytes(self.data[:100]);calls=[]
  class Opener:
   def open(_,req,timeout):
    calls.append(req.get_header('Range'));offset=int(calls[-1][6:-1]);self.assertEqual(self.path.read_bytes(),b'broken')
    if len(calls)==2:raise urllib.error.HTTPError(req.full_url,503,'temporary',{},None)
    body=self.data[offset:200] if len(calls)==1 else self.data[offset:]
    return Response(body,206,{'Content-Range':f'bytes {offset}-{self.size-1}/{self.size}','Content-Length':str(self.size-offset)})
  with patch('urllib.request.build_opener',return_value=Opener()):self.fetch()
  self.assertEqual(calls,['bytes=100-','bytes=200-','bytes=200-']);self.assertEqual(self.stop.delays,[2,4]);self.assertEqual(self.path.read_bytes(),self.data)
 def test_retry_exhaustion(self):
  self.part.write_bytes(self.data[:100]);calls=[]
  class Opener:
   def open(_,req,timeout):calls.append(req.get_header('Range'));raise urllib.error.HTTPError(req.full_url,429,'temporary',{},None)
  with patch('urllib.request.build_opener',return_value=Opener()),self.assertRaises(urllib.error.HTTPError):self.fetch()
  self.assertEqual(calls,['bytes=100-']*3);self.assertEqual(self.part.read_bytes(),self.data[:100]);self.assertEqual(self.stop.delays,[2,4]);self.assertFalse(self.path.exists())
 def test_cancel_during_delay(self):
  calls=[]
  def fail(*_):calls.append(1);raise TimeoutError('connection')
  def wait(seconds):self.stop.set();return True
  self.stop.wait=wait
  with patch.dict(G,{'_fetch_model_once':fail}),self.assertRaisesRegex(RuntimeError,'cancelled'):self.fetch()
  self.assertEqual(calls,[1])
 def test_permanent_error_and_tls_no_retry(self):
  for error in [urllib.error.HTTPError('https://fixture',403,'forbidden',{},None),urllib.error.URLError(ssl.SSLCertVerificationError('bad certificate')),ValueError('invalid range'),PermissionError('disk')]:
   with self.subTest(error=error):
    with patch.dict(G,{'_fetch_model_once':lambda *_: (_ for _ in ()).throw(error)}),self.assertRaises(type(error)):self.fetch()
    self.assertFalse(self.stop.delays)
 def test_symlink_and_directory_refused(self):
  other=self.root/'other';other.write_bytes(b'untouched');self.path.symlink_to(other)
  with self.assertRaises(ValueError):self.fetch()
  self.assertEqual(other.read_bytes(),b'untouched');self.path.unlink();self.path.mkdir()
  with self.assertRaises(ValueError):self.fetch()
 def test_old_pins_and_policy(self):
  source=ROOT.parent/'Source/Common/StudioSetupRecovery445.cs'
  if source.is_file():
   text=source.read_text();self.assertIn('attempt<2',text);self.assertIn('2*(attempt+1)',text);self.assertIn('HttpStatusCode.RequestTimeout',text)
  self.assertEqual(W['REV'],'80da2d8bfee42b0e836fc3a9890373e5defc00a6');self.assertEqual(W['MODELS']['base'],(147951465,'60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe'))
  old=runpy.run_path(str(ROOT.parent/'Next304/Flutter/assets/environment/whisper_job.py')) if (ROOT.parent/'Next304/Flutter/assets/environment/whisper_job.py').is_file() else None
  if old:self.assertEqual(W['REV'],old['REV']);self.assertEqual(W['MODELS']['base'],old['MODELS']['base'])
 def test_mobile_source_wiring(self):
  lib=ROOT/'Flutter/lib';helper=(lib/'environment_transfer_recovery.dart').read_text()
  for name in ['llama','whisper','diffusion','voice','aivis_frontend','wheels','teto_preparation']:
   text=(lib/f'bundled_{name}.dart').read_text();self.assertIn("import 'environment_transfer_recovery.dart';",text);self.assertIn('retrySetupTransfer(',text)
   if name not in ['wheels','teto_preparation']:self.assertIn('publishVerifiedSetupFile(part,target,check:cancel.check)',text)
  self.assertIn('attempt >= 2',helper);self.assertIn('tick < 20*(attempt+1)',helper);self.assertIn('await backup.rename(target.path)',helper)
  self.assertIn('Repair corrupt Whisper',(lib/'environment_whisper.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
