"""Source integration and host PCM pipe references; no Windows runtime claim."""
from pathlib import Path
import unittest, subprocess, shutil, struct, random, math
ROOT=Path(__file__).resolve().parents[1]
class WindowsCapture(unittest.TestCase):
 def test_wgc_wiring(self):
  s=(ROOT/'Flutter/lib/platform/windows_capture_adapter.dart').read_text(); c=(ROOT/'Flutter/lib/platform/capture_adapter.dart').read_text(); ui=(ROOT/'Flutter/lib/main.dart').read_text(); live=(ROOT/'Flutter/lib/live_capture.dart').read_text()
  for token in ['EnumWindows','GetWindowThreadProcessId','DwmGetWindowAttribute','process==pid','api.process(window.handle)==window.processId','dup_frames=1','display_border=1','resize_mode=scale_aspect','hwdownload,format=bgra','filter=gfxcapture','if(!captureWindowValid(window))']:
   self.assertIn(token,s)
  self.assertIn('if(window!=null)return openWindowsCaptureWindow',c)
  self.assertIn('await capture.start(id,audio:includeAudio,window:window,audioDevice:audioDevice,portalMode:portalMode)',ui)
  self.assertIn('window!=null&&!captureWindowValid(window)',live)
  self.assertIn('s.audioProcess?.kill()',live)
  self.assertIn("s.closed||s.audioState=='failed'",live)
 def test_audio_contract(self):
  s=(ROOT/'Flutter/lib/platform/windows_capture_adapter.dart').read_text(); live=(ROOT/'Flutter/lib/live_capture.dart').read_text(); ui=(ROOT/'Flutter/lib/main.dart').read_text()
  for token in ['Alternative name','seen.add(value)',"value.startsWith('@device_')","!value.contains(':')","'-ar','48000','-ac','2','-c:a','pcm_s16le'",'runInShell:false']:
   self.assertIn(token,s)
  self.assertIn('CaptureFramer(960*4)',live);self.assertIn('s.pipe.publishPcm(pcm,pts)',live);self.assertIn('audioProcess?.kill()',live);self.assertIn('選択したアプリ専用音声ではありません',ui)
 @unittest.skipUnless(shutil.which('ffmpeg'),'ffmpeg unavailable')
 def test_actual_pcm_pipe(self):
  # Synthetic sine only; no host audio device access. Same output format as DirectShow.
  raw=subprocess.check_output(['ffmpeg','-hide_banner','-loglevel','error','-f','lavfi','-i','sine=frequency=440:sample_rate=48000:duration=0.4','-vn','-ar','48000','-ac','2','-c:a','pcm_s16le','-flush_packets','1','-f','s16le','pipe:1'],timeout=10)
  self.assertEqual(len(raw),19200*4); size=960*4; rng=random.Random(342);queue=bytearray();out=[];i=0
  while i<len(raw):
   n=rng.randrange(1,12345);queue.extend(raw[i:i+n]);i+=n
   while len(queue)>=size:out.append(bytes(queue[:size]));del queue[:size]
  self.assertEqual(len(out),20);self.assertEqual(b''.join(out),raw);self.assertFalse(queue)
  samples=struct.unpack('<'+'h'*(len(raw)//2),raw);self.assertGreater(max(samples),1000);self.assertTrue(all(l==r for l,r in zip(samples[::2],samples[1::2])))
  print('[PASS] FFmpeg synthetic PCM: 20 x 20ms packets, stereo PCM16 48kHz')
if __name__=='__main__':unittest.main()
