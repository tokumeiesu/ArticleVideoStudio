"""Source-level regression checks, deliberately not a Dart compiler substitute."""
from pathlib import Path
import re, unittest
ROOT=Path(__file__).resolve().parents[1]
LIB=ROOT/'Flutter/lib'
def src(name):return (LIB/name).read_text(encoding='utf8')
class Startup555(unittest.TestCase):
 def test_preview_io_owned_by_host_and_real_status_checks(self):
  view=src('comfy_frontend_preview482.dart');host=src('comfy_frontend_host482.dart')
  self.assertNotIn('HttpClient()',view)
  self.assertIn('await host.verifyPreview555()',view)
  self.assertIn("import 'dart:io';",host)
  probe=host.split('Future<void> verifyPreview555()',1)[1].split('Future<void> close()',1)[0]
  for marker in ('http.getUrl(address).timeout(limit)','request.close().timeout(limit)','response.drain<void>().timeout(limit)','request.followRedirects=false',"http.findProxy=(_)=>'DIRECT'",'index!=200||api!=503','finally{http.close(force:true);}'):self.assertIn(marker,probe)
 def test_subtitle_reader_is_used_and_malformed_saved_data_is_rejected(self):
  dock=src('generation_docks.dart');meta=src('media_analysis_metadata555.dart')
  self.assertIn('mediaAnalysisSubtitle555(subtitleAsset)',dock)
  self.assertNotIn("subtitleAsset!['legacy']['subtitle436']",dock)
  self.assertIn('if(clip!=null&&subtitleText!=null)',dock)
  self.assertIn('validMediaAnalysis555(rawSaved)',dock)
  self.assertIn('if(saved!=null)...[_result',dock)
  self.assertIn("subtitle is Map ? subtitle['text'] : null",meta)
  self.assertIn('text is String ? text : null',meta)
 def test_async_catch_and_lease_release(self):
  self.assertIn("return await setupBundledAivisHub(context)",src('bundled_aivis_frontend.dart'))
  self.assertIn('return await bundledVideo444Present()',src('environment_diffusion.dart'))
  memory=src('inference_memory.dart')
  self.assertIn('owner?._releaseExclusive()',memory)
  self.assertNotIn('owner.notifyListeners()',memory)
  self.assertIn('_exclusiveSetup=null;notifyListeners()',memory)
 def test_new_local_imports_resolve_and_dart_cases_exist(self):
  for name in ('generation_docks.dart','comfy_frontend_preview482.dart','comfy_frontend_host482.dart','media_analysis_metadata555.dart'):
   for path in re.findall(r"^import '([^']+)';",src(name),re.M):
    if ':' not in path:self.assertTrue((LIB/path).is_file(),path)
  for name in ('comfy_frontend_host482_test.dart','media_analysis_metadata555_test.dart','inference_memory_test.dart'):
   self.assertTrue((ROOT/'Flutter/test'/name).is_file())
if __name__=='__main__':unittest.main(verbosity=2)
