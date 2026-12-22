import importlib.util, plistlib, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

class IOSDisplay(unittest.TestCase):
 def test_staging_preserves_existing_modes(self):
  spec=importlib.util.spec_from_file_location('avs_stage',ROOT/'Tools/adapter_support.py')
  module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
  with tempfile.TemporaryDirectory() as tmp:
   path=Path(tmp)/'ios/Runner/Info.plist'
   path.parent.mkdir(parents=True)
   path.write_bytes(plistlib.dumps({'UIBackgroundModes':['audio']}))
   for _ in range(2):module.enable_apple_local_speech(Path(tmp),'ios')
   self.assertEqual(plistlib.loads(path.read_bytes())['UIBackgroundModes'],['audio','screen-capture'])
 def test_public_scoped_audio_path(self):
  root=ROOT/'Adapters/Apple/avs_native/ios'
  native=(root/'Classes/AvsSystemCapture762.m').read_text(encoding='utf8')
  pod=(root/'avs_native.podspec').read_text(encoding='utf8')
  self.assertIn('[picker present]',native)
  self.assertIn('SCStreamFrameInfoVideoOrientation',native)
  self.assertIn('SCStreamOutputTypeScreen',native)
  self.assertIn('c.capturesAudio=self.audio',native)
  self.assertIn('c.excludesCurrentProcessAudio=YES',native)
  self.assertIn('SCStreamOutputTypeAudio',native)
  self.assertIn('avs_apple_capture776_audio_available',pod)
  self.assertNotIn('SCStreamOutputTypeMicrophone',native)
  self.assertNotIn('SCShareableContent',native)
  self.assertIn("s.weak_frameworks = 'ScreenCaptureKit'",pod)
  for kind in ('available','start','state','poll','stop'):
   self.assertIn('avs_apple_capture762_'+kind,native)
   self.assertIn('avs_apple_capture762_'+kind,pod)
if __name__=='__main__':unittest.main()
