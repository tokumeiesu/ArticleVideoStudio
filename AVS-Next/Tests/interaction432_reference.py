"""Host reference checks; Rust/Flutter widget tests require their SDKs."""
from pathlib import Path
import unittest, math, tempfile, wave, struct
R=Path(__file__).resolve().parents[1]
read=lambda name:(R/name).read_text()
class Interaction(unittest.TestCase):
 def test_pcm_impulse_minmax(self):
  # A peak between legacy stride samples must survive the envelope.
  samples=[(0,0)]*48000;samples[3]=(32767,-32768);samples[33007]=(-22000,20000)
  with tempfile.TemporaryDirectory() as d:
   p=str(Path(d)/'peak.wav')
   with wave.open(p,'wb') as f:f.setparams((2,2,48000,0,'NONE','not compressed'));f.writeframes(b''.join(struct.pack('<hh',*s) for s in samples))
   with wave.open(p,'rb') as f:pcm=list(struct.iter_unpack('<hh',f.readframes(48000)))
   for bins in (256,512,1024,4096):
    lo=[];hi=[]
    for i in range(bins):
     a=i*len(pcm)//bins;b=math.ceil((i+1)*len(pcm)/bins);v=pcm[a:b];lo.append(min(min(t) for t in v));hi.append(max(max(t) for t in v))
    self.assertEqual(min(lo),-32768);self.assertEqual(max(hi),32767)
    self.assertIn(-22000,lo);self.assertIn(20000,hi)
 def test_wiring(self):
  core=read('Core/avs_core/src/lib.rs');gui=read('Flutter/lib/main.dart');strip=read('Flutter/lib/timeline_media430.dart');wave=read('Core/avs_core/src/wave.rs');speech=read('Flutter/lib/speech_docks.dart');prod=read('Flutter/lib/speech_production.dart')
  for text in ('SelectPreview','source_extent','selection_partial_and_atomic'):self.assertIn(text,core)
  self.assertIn('select_preview',read('Flutter/lib/project_session.dart'));self.assertIn('resizeLeftRight',gui);self.assertIn('maxTrimDuration:',gui);self.assertIn('shortcutEventReservedForInput(event)',gui);self.assertIn('event.character?.runes',read('Flutter/lib/workspace_shortcuts.dart'))
  for text in ('minima','maxima','thumbs<=24','bins<=4096','pyramid.range(a,b'):self.assertIn(text,wave)
  for text in ('stripBins','group=request','gaplessPlayback','thumb_limit\':1'):self.assertIn(text,strip)
  for text in ('ReorderableListView','onSecondaryTapUp','話者を追加','会話設定','FractionallySizedBox'):self.assertIn(text,speech)
  self.assertIn('setTurnAudio',prod);self.assertIn('reorderTurn',prod);self.assertIn('retiredDocks',read('Flutter/lib/workspace_profile.dart'));self.assertIn('nativeGpuPreviewSupported',read('Flutter/lib/native_gpu_preview.dart'));self.assertIn('AVS_NEXT_WINDOWS_GPU_TEXTURE',read('Adapters/Windows/native_library.dart'))
if __name__=='__main__':unittest.main()
