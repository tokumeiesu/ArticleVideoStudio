"""Real process/filesystem test for protocol 595 (substitute host, not voice synthesis)."""
import json, os, pathlib, runpy, shutil, sys, tempfile, threading, time, unittest
R=pathlib.Path(__file__).resolve().parents[1]
D=R/'Flutter/assets/daw_runtime'
HOST='''import json,os,pathlib,struct,sys,time,wave
root=pathlib.Path(sys.argv[1]);mode=sys.argv[2];out=pathlib.Path(sys.argv[3]);cache=root/'Cache';log=cache/'calls595';
with log.open('a') as f:f.write(mode if mode.startswith('--') else 'single');f.write('\\n')
def emit(dest):
 dest=pathlib.Path(dest);tmp=dest.with_suffix('.tmp')
 with wave.open(str(tmp),'wb') as w:w.setparams((2,2,44100,4410,'NONE',''));w.writeframes(struct.pack('<hh',500,500)*4410)
 tmp.rename(dest)
if mode=='--batch595':
 for i,(score,dest) in enumerate(json.loads(out.read_text())):
  emit(dest)
  if i==0 and os.environ.get('AVS_TEST_BATCH595')=='fail':sys.exit(7)
  if i==0 and os.environ.get('AVS_TEST_BATCH595')=='wait':time.sleep(30)
else:emit(out)
'''
class Vocal595(unittest.TestCase):
 def setUp(self):
  if os.name=='nt':self.skipTest('POSIX substitute executable')
  self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup);self.root=pathlib.Path(self.temp.name)
  self.worker=self.root/'worker';shutil.copytree(D,self.worker);shutil.copyfile(R/'Flutter/assets/environment/inference_budget.py',self.worker/'inference_budget.py')
  self.bundle=self.root/'bundle';(self.bundle/'host').mkdir(parents=True);(self.bundle/'voicebanks/teto').mkdir(parents=True)
  (self.bundle/'voicebanks/teto/voice.wav').write_bytes(b'fixture')
  (self.bundle/'host/avs-batch595.txt').write_text('AVS OpenUtau batch protocol 595\n')
  host=self.bundle/'host/AvsOpenUtauHost';host.write_text(f'#!{sys.executable}\n'+HOST);host.chmod(0o755)
  self.ou=runpy.run_path(str(self.worker/'MidiR129a/openutau.py'));self.sha=self.ou['seal'](self.bundle)
  self.entry=runpy.run_path(str(self.worker/'openutau_admission.py'))['execute_batch589'];self.cache=self.root/'cache'
  config={'singer':'fixture','phonemizer':'JapaneseVCVPhonemizer','source':'fixture','license':'fixture'}
  score={'ppq':480,'end':480,'tempos':[{'tick':0,'us':500000}],'programs':[0]*16,'notes':[{'id':1,'track':0,'channel':0,'start':0,'length':480,'pitch':60,'velocity':90,'lyric':'あ'}]}
  self.request=self.root/'request.json';self.request.write_text(json.dumps([{'score':{**score,'notes':[{**score['notes'][0],'pitch':60+i}]},'track':0,'channel':0,'config':config} for i in range(3)]))
 def calls(self):return (self.cache/self.sha/'data/Cache/calls595').read_text().splitlines()
 def render(self,name,cancel=None):return self.entry(self.bundle,self.sha,'openutau-batch',self.request,self.root/name,self.cache,cancel)
 def test_three_misses_one_host_then_cache(self):
  self.assertEqual(self.render('first'),{'count':3});self.assertEqual(self.calls(),['--batch595'])
  for i in range(3):self.assertEqual(json.loads((self.root/f'first/phrase-{i}/receipt.json').read_text())['wav']['frames'],4410)
  self.render('again');self.assertEqual(self.calls(),['--batch595'])
  next((self.cache/self.sha/'avs-phrases589').glob('*.wav')).write_bytes(b'bad');self.render('repair');self.assertEqual(self.calls(),['--batch595','single'])
 def test_partial_failure_fallback_only_missing(self):
  from unittest.mock import patch
  with patch.dict(os.environ,{'AVS_TEST_BATCH595':'fail'}):self.render('fail')
  self.assertEqual(self.calls(),['--batch595','single','single']);self.assertTrue((self.root/'fail/batch595.failure.txt').is_file())
  self.render('again');self.assertEqual(len(self.calls()),3)
 def test_cancellation_no_fallback(self):
  from unittest.mock import patch
  cancel=self.root/'cancel';receipt=self.root/'cancelled/phrase-0/receipt.json'
  def stop():
   end=time.monotonic()+5
   while not receipt.exists() and time.monotonic()<end:time.sleep(.02)
   cancel.touch()
  thread=threading.Thread(target=stop);thread.start();start=time.monotonic()
  try:
   with patch.dict(os.environ,{'AVS_TEST_BATCH595':'wait'}):
    with self.assertRaises(InterruptedError):self.render('cancelled',cancel)
  finally:thread.join(6)
  self.assertLess(time.monotonic()-start,8);self.assertEqual(self.calls(),['--batch595']);self.assertTrue(receipt.exists())
  self.render('resume');self.assertEqual(self.calls(),['--batch595','--batch595'])
 def test_host_source_and_capability(self):
  s=(D/'OpenUtauR128a/AvsHeadlessR128a.cs').read_text();self.assertEqual(s.count('doc.Initialize('),1);self.assertIn('RenderOne(doc,pump,job[0],job[1])',s);self.assertIn('new LoadProjectNotification(project)',s)
  self.assertIn('avs-batch595.txt',(D/'OpenUtauR129e/manage.py').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
