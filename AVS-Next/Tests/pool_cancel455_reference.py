"""Host source wiring and independent real FFmpeg subprocess termination fixture.
The Dart implementation is tested separately by Flutter/test/media_cancel455_test.dart.
"""
import pathlib, shutil, subprocess, tempfile, time, unittest
R=pathlib.Path(__file__).resolve().parents[1]/'Flutter/lib'
def read(n): return (R/n).read_text(encoding='utf8')
class Cancel455(unittest.TestCase):
 def test_wiring(self):
  helper=read('media_cancel455.dart');main=read('main.dart');lease=read('pool_import454.dart')
  for s in ['MediaCancelled455','Timer.periodic','ProcessSignal.sigkill','await sink.close()','await Future.wait<dynamic>(tasks)','await sink.writeFrom(chunk)']: self.assertIn(s,helper)
  for s in ['batch.mediaCancel=MediaCancel455','copyMedia455(file.openRead()','cancel:batch?.mediaCancel','batch.mediaCancel=null','poolImport454?.cancelled=true','batch.revisionForCommit(session)']:self.assertIn(s,main)
  self.assertIn('mediaCancel?.request()',lease)
  for name in ['media_direct_import.dart','media_vfr_import.dart','media_import.dart']:
   s=read(name);self.assertIn('watchMediaProcess455(p,cancel)',s);self.assertIn('waitMediaProcess455(p,out,err)',s);self.assertIn('cancel?.check()',s)
  for name in ['media_direct_import.dart','media_vfr_import.dart']:
   s=read(name);self.assertIn('catch(_){cancel?.check();return null;}',s);self.assertIn('mediaProbe455(probe,',s)
 @unittest.skipUnless(shutil.which('ffmpeg'),'FFmpeg missing')
 def test_real_child_reference(self):
  with tempfile.TemporaryDirectory() as tmp:
   output=pathlib.Path(tmp)/'partial.wav';marker=pathlib.Path(tmp)/'.cancel455'
   p=subprocess.Popen(['ffmpeg','-nostdin','-v','error','-re','-f','lavfi','-i','sine=frequency=400:sample_rate=48000','-t','30','-f','wav',str(output)],stdout=subprocess.PIPE,stderr=subprocess.PIPE)
   try:
    deadline=time.monotonic()+5
    while not output.exists() and p.poll() is None and time.monotonic()<deadline:time.sleep(.02)
    self.assertTrue(output.exists());self.assertIsNone(p.poll());marker.write_text('cancel')
    if marker.exists():p.kill()
    p.communicate(timeout=5);self.assertNotEqual(p.returncode,0);output.unlink();self.assertFalse(output.exists())
   finally:
    if p.poll() is None:p.kill();p.communicate(timeout=5)
if __name__=='__main__':unittest.main(verbosity=2)
