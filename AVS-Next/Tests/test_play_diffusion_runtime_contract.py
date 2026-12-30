from pathlib import Path
import re,unittest
p=Path(__file__).resolve().parent.parent
class PlayRuntimeContract(unittest.TestCase):
 def test_delivery_contract(self):
  k=(p/'Adapters/Android/AvsPlayDiffusion.kt').read_text(encoding='utf-8')
  for token in ('"avs_diffusion"','SplitInstallManagerFactory','startConfirmationDialogForResult','findLibrary(library)','Status.CANCELED','Status.FAILED','unregisterListener'):
   self.assertIn(token,k)
  self.assertNotIn('https://',k)
 def test_binary_path_crosses_isolate_boundary(self):
  b=(p/'Flutter/lib/bundled_diffusion.dart').read_text(encoding='utf-8')
  for run in ('_nativeRun','_runVideo444'):
   self.assertIn('Isolate.run(()=>'+run+'(path,output,marker,d,threads,backend,playPath))',b)
  self.assertLess(b.index('check:cancel.check,install:true'),b.index('previous=(await _selected'))
 def test_only_missing_plugin_falls_back_to_direct_loader(self):
  b=(p/'Flutter/lib/bundled_diffusion_runtime.dart').read_text(encoding='utf-8')
  self.assertIn('on MissingPluginException{throw StateError(',b)
  self.assertIn('if(!Platform.isAndroid || !platform.bundledDiffusionRuntimeSupported || !isPlayDiffusionDistribution)return null;',b)
  self.assertIn("playPath==null?platform.openBundledDiffusion(backend):DynamicLibrary.open(playPath)",b)
  self.assertIn("('avs_diffusion_e11_abi')()!=11003",b)
if __name__=='__main__':unittest.main()

