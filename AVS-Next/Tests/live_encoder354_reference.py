"""FFmpeg host preflight reference: actual encode/decode, not Dart or GPU verification."""
import pathlib,re,subprocess,tempfile,unittest,os,json
from live_recording350_reference import args,FF,FP,boxes
ROOT=pathlib.Path(__file__).resolve().parents[1]

def preflight(hevc,streaming,name=None):
 w,h=(1280,720) if streaming else (768,432)
 if name:
  options=['-c:v',name,'-pix_fmt','nv12','-bf','0']
  if not streaming:options+=['-b:v','1991k']+(['-tag:v','hvc1'] if hevc else [])
 else:
  options=args(('liveStream' if streaming else 'liveRecord')+('Hevc' if hevc else 'Av1'))+['-pix_fmt','yuv420p']
 options+=['-g','60' if streaming else '30']
 if streaming:options+=['-keyint_min','60','-b:v','4000k','-minrate','4000k','-maxrate','4000k','-bufsize','8000k']
 options+=args('liveStreamMux' if streaming else 'liveRecordMux')
 with tempfile.TemporaryDirectory() as td:
  path=pathlib.Path(td)/('probe.flv' if streaming else 'probe.mp4')
  p=subprocess.run([FF,*args('liveRecordPrefix'),'-f','lavfi','-i',f'color=c=black:s={w}x{h}:r=30,format=rgba','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-map','0:v:0','-map','1:a:0','-t','0.2',*options,str(path)],capture_output=True,timeout=12)
  if p.returncode!=0:return False
  decoded=subprocess.run([FF,'-v','error','-xerror','-i',str(path),'-map','0:v:0','-map','0:a:0','-progress','pipe:1','-nostats','-f','null','-'],check=True,capture_output=True,text=True,timeout=12)
  assert max(map(int,re.findall(r'^frame=\s*(\d+)',decoded.stdout,re.M)))>=6
  streams=json.loads(subprocess.check_output([FP,'-v','error','-count_frames','-show_streams','-of','json',str(path)],timeout=10))['streams']
  v=next(s for s in streams if s['codec_type']=='video');a=next(s for s in streams if s['codec_type']=='audio')
  assert int(v['nb_read_frames'])==6 and int(a['nb_read_frames'])>0
  assert (v['codec_name'],v['width'],v['height'])==('hevc' if hevc else 'av1',w,h)
  assert a['codec_name']=='aac'
  if not streaming:assert b'moov' in boxes(path) and b'moof' not in boxes(path)
  return True
class EncoderPreflight(unittest.TestCase):
 @unittest.skipUnless(FF and FP,'FFmpeg unavailable')
 def test_software_profiles(self):
  for hevc in (True,False):
   for streaming in (True,False):
    with self.subTest(hevc=hevc,streaming=streaming):self.assertTrue(preflight(hevc,streaming))
 @unittest.skipUnless(FF and FP,'FFmpeg unavailable')
 def test_registered_hardware_not_assumed(self):
  listing=subprocess.check_output([FF,'-hide_banner','-encoders'],text=True)
  names=set(re.findall(r'^\s*V\S{5}\s+(\S+)\s',listing,re.M))
  self.assertIn('libx265',names);self.assertIn('libaom-av1',names)
  for hevc in (True,False):
   for suffix in ('nvenc','qsv','amf'):
    name=('hevc' if hevc else 'av1')+'_'+suffix
    if name in names:
     print(f'  {name}: local preflight {"PASS" if preflight(hevc,False,name) else "unavailable"}',flush=True)
  # A deliberately invalid encoder cannot be accepted as a usable plan.
  self.assertFalse(preflight(True,False,'avs_invalid_encoder'))
 def test_wiring(self):
  r=(ROOT/'Flutter/lib/live_recording.dart').read_text();m=(ROOT/'Flutter/lib/main.dart').read_text();e=(ROOT/'Flutter/lib/platform/live_encoder.dart').read_text()
  for token in ['mode!=LiveEncoderMode.software','mode!=LiveEncoderMode.hardware','if(!names.contains(plan.name))continue','check();if(ok)return plan','await dir.delete(recursive:true)','-vaapi_device','format=nv12,hwupload','-allow_sw','decoded.code==0','-t\',\'0.2']:
   self.assertIn(token,e)
  self.assertLess(r.index('await selectLiveEncoder'),r.index('await ServerSocket.bind'))
  self.assertIn('current:()=>current()&&!stop.requested',r);self.assertIn('stream.args(vs.port,aus.port,encoder:encoder)',r)
  self.assertEqual(m.count('DropdownButton<LiveEncoderMode>'),2)
  self.assertEqual(m.count('onEncoder:(name)'),2)
  self.assertIn('runInShell:false',e);self.assertNotIn('youtubeDestination',e);self.assertNotIn('rtmps://',e)
if __name__=='__main__':unittest.main(verbosity=2)
