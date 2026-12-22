"""Actual portable PCM converter and static integration checks (not a macOS SDK test)."""
import ctypes, math, random, subprocess, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CLASSES=ROOT/'Adapters/Apple/avs_native/macos/Classes'
class MacCapture(unittest.TestCase):
 def test_pcm_converter(self):
  with tempfile.TemporaryDirectory() as tmp:
   tmp=Path(tmp);source=tmp/'test.c';lib=tmp/'test.so'
   source.write_text('#include "AvsCapture345PCM.h"\nint16_t sample(float f){return avs_capture345_pcm(f);}\n')
   subprocess.run(['cc','-shared','-fPIC','-I',str(CLASSES),str(source),'-lm','-o',str(lib)],check=True)
   f=ctypes.CDLL(str(lib)).sample;f.argtypes=[ctypes.c_float];f.restype=ctypes.c_int16
   rng=random.Random(345)
   for x in [float('nan'),float('inf'),float('-inf'),0,1,-1]+[rng.uniform(-2,2) for _ in range(10000)]:
    x=ctypes.c_float(x).value;expected=0 if not math.isfinite(x) else min(32767,max(-32768,round(x*32768)))
    self.assertEqual(f(x),expected)
 def test_native_contract(self):
  s=(CLASSES/'AvsCapture345.m').read_text()
  for token in ['SCContentSharingPicker.sharedPicker','SCContentSharingPickerModeSingleApplication','SCContentSharingPickerModeSingleWindow','SCContentSharingPickerModeSingleDisplay','allowsChangingSelectedContent=NO','excludesCurrentProcessAudio=YES','config.sampleRate=48000','config.channelCount=2','avs_sc_audio_pop785(&audioQueue','self.state=-1','if(self.stopping)','stopCaptureWithCompletionHandler','@available(macOS 14.0,*)','self.frame=data','kCIFormatRGBA8','FRAME (W*H*4)']:
   self.assertIn(token,s)
 def test_ffi_build_and_ui_wiring(self):
  p=(ROOT/'Adapters/Apple/avs_native/macos/avs_native.podspec').read_text();d=(ROOT/'Flutter/lib/platform/macos_capture_adapter.dart').read_text();n=(CLASSES/'AvsCapture345.m').read_text();a=(ROOT/'Flutter/lib/platform/capture_adapter.dart').read_text();build=(ROOT/'Tools/adapter_support.py').read_text();ui=(ROOT/'Flutter/lib/main.dart').read_text()
  for suffix in ['available','start','state','poll','stop']:
   name='avs_apple_capture345_'+suffix
   for text in [p,d,n]:self.assertIn(name,text)
  for token in ['macScreenCaptureAvailable','startMacCapture','pollMacAudio','pollMacCapture','stopMacCapture']:self.assertIn(token,a)
  self.assertIn("s.weak_frameworks = 'ScreenCaptureKit'",p);self.assertIn("target=='macos' and (not all('_avs_apple_capture345_'",build);self.assertIn('OSの共有ピッカー',ui);self.assertIn('captureNativeAppAudio538?',ui)
  self.assertNotIn('Platform.isIOS||',a)
 def test_scoped_picker_restricts_to_the_selected_target(self):
  s=(CLASSES/'AvsCapture345.m').read_text()
  d=(ROOT/'Flutter/lib/platform/macos_capture_adapter.dart').read_text()
  pod=(ROOT/'Adapters/Apple/avs_native/macos/avs_native.podspec').read_text()
  build=(ROOT/'Tools/adapter_support.py').read_text()
  self.assertIn('if(scope<0||scope>3)return 0;',s)
  for i,mode in enumerate(('SingleDisplay','SingleWindow','SingleApplication'),1):
   self.assertIn(f'case {i}: c.allowedPickerModes=SCContentSharingPickerMode{mode};break;',s)
  for text in (s,d,pod,build):self.assertIn('avs_apple_capture761_start_scoped',text)
  self.assertIn('mode!=0&&scoped==null',d)
 def test_ui_capability538(self):
  for name in ('Windows','Linux','Android','macOS','iOS'):
   self.assertIn('captureNativeAppAudio538=>'+str(name=='macOS').lower(),(ROOT/'Adapters'/name/'native_library.dart').read_text())
if __name__=='__main__':unittest.main()
