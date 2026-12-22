"""Real FFmpeg fallback CLI comparison; Dart reader/mailbox have separate SDK tests."""
import pathlib,re,subprocess,tempfile,unittest,shutil
ROOT=pathlib.Path(__file__).resolve().parents[1]
LIB=ROOT/'Flutter/lib'
class Import456(unittest.TestCase):
 def test_wiring(self):
  helper=(LIB/'media_progress456.dart').read_text();main=(LIB/'main.dart').read_text();vfr=(LIB/'media_vfr_import.dart').read_text();direct=(LIB/'media_direct_import.dart').read_text()
  for s in ['readIntoSync(_buffer)','readIntoSync(out,written,n)','percent==_percent','elapsedMilliseconds<500','m.end!=raw.length']:self.assertIn(s,helper)
  for s in ['Timer.periodic(const Duration(milliseconds:500)','!identical(batch.mediaCancel,token)','progressTimer?.cancel()','mailbox.deleteSync()','importProgress456:pendingImportProgress456']:self.assertIn(s,main)
  for s in ["progress.report('vfr',completed:pts","progress.report('pack',completed:i","reader.readExact(n)","timeReader.readByte()!=-1","invalid=true;p.kill()","ByteData(65536)"]:self.assertIn(s,vfr)
  self.assertIn("progress.report('pcm',completed:pcmBytes-remaining",direct)
  self.assertIn('LinearProgressIndicator(value:actions.importProgress456)',(LIB/'material_pool_dock.dart').read_text())
 @unittest.skipUnless(shutil.which('ffmpeg'),'FFmpeg unavailable')
 def test_real_ffmpeg_fallback(self):
  # Run actual production vfrFrameArgs (only literal arguments and input/output).
  text=(LIB/'media_vfr_import.dart').read_text();block=text.split('List<String> vfrFrameArgs',1)[1].split('];',1)[0].split('=>[',1)[1];tokens=re.findall(r"'([^']*)'|\b(input|output)\b",block)
  with tempfile.TemporaryDirectory() as d:
   d=pathlib.Path(d);src=d/'irregular.mp4'
   subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','testsrc2=s=320x180:r=30:d=4','-vf',"select='not(eq(mod(n,5),2))'",'-fps_mode','vfr','-c:v','mpeg4','-threads:v','1',str(src)],check=True,timeout=30)
   pts=[];outputs=[]
   for old in [True,False]:
    out=d/f'{old}.mpjpeg';args=[lit if lit else str(src if var=='input' else out) for lit,var in tokens]
    if old:args=[x.replace('showinfo=checksum=0','showinfo') for x in args if x!='-nostats']
    res=subprocess.run(['ffmpeg',*args],capture_output=True,check=True,timeout=30)
    pts.append(re.findall(rb'\bn:\s*(\d+)\s+pts:\s*(-?\d+)\s+pts_time:.*?\bs:(\d+)x(\d+)\b',res.stderr));outputs.append(out.read_bytes())
   self.assertEqual(len(pts[0]),96);self.assertEqual(pts[0],pts[1]);self.assertEqual(outputs[0],outputs[1]);print('Actual production FFmpeg args: 96 timestamps and multipart JPEG bytes identical',len(outputs[1]))
if __name__=='__main__':unittest.main(verbosity=2)
