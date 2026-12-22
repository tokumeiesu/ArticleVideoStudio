"""Filesystem model lookup regressions plus Flutter integration source guards."""
import json,re,sys,tempfile,unittest
from pathlib import Path
R=Path(__file__).resolve().parents[1];A=R/'Flutter/assets/embedded_python';L=R/'Flutter/lib'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
from comfy_backend483 import manager_model_config526,MODEL_CATEGORIES526
from comfy_model_store509 import manager_model_args527,model_store509

def text(n):return (L/n).read_text(encoding='utf8')
class MediaModels559(unittest.TestCase):
 def test_all_categories_desktop_mobile_agree(self):
  all_names={x for v in MODEL_CATEGORIES526.values() for x in v}
  source=text('comfy_model_library559.dart');names=set(re.findall(r"'([^']+)'",source.split('const modelCategories559=')[1].split(';')[0]))
  self.assertEqual(all_names,names)
  self.assertEqual(len(names),28)
  with tempfile.TemporaryDirectory() as d:
   base=Path(d)/'ai-runtime';base.mkdir();root=model_store509(base);upstream=base/'comfy-upstream-v1';upstream.mkdir();scratch=base/'scratch';scratch.mkdir();mobile=base/'session';mobile.mkdir()
   for n in names:(root/n).mkdir()
   (root/'diffusers'/'nested').mkdir();(root/'diffusers'/'nested'/'model_index.json').write_text('{}')
   a=json.loads(manager_model_config526(base,scratch).read_text())['avs_shared_models']
   args=manager_model_args527(dict(root=str(upstream),manager_shared_models527=True,manager515=True,manager_approved515=True,shared_models509=False,op='mobile_backend_session508'),mobile)
   b=json.loads(Path(args[1]).read_text())['avs_shared_models']
   self.assertEqual(a,b);self.assertEqual({x for k,v in a.items() if k not in ('is_default','base_path') for x in v.split('\n')},names)
 def test_store_roots_and_streaming(self):
  s=text('comfy_model_library559.dart')
  for marker in ("mobile?base.path:_join559(base.path,'private-python-v1')","mobile:platform.bundledWorkflowSupported","source.openRead()","await out.writeFrom(data)","count!=size","sha256.bind(row.file.openRead())","followLinks:false","resolveSymbolicLinks()","await part.rename(current.path)","library-staging559","library-parked559","await row.file.rename(target.path)","getDirectoryPath()","environmentTasks.run<bool>(modelTask559"):
   self.assertIn(marker,s)
  self.assertNotIn('readAsBytes',s)
 def test_preview_output_identity_and_real_worker(self):
  d=text('generation_docks.dart');p=text('ai_production.dart');w=text('workflow_canvas435.dart');m=text('comfy_media559.dart')
  for marker in ('previewIds558.contains(audio.promptId)','previewIds558.contains(video.promptId)','previewGraph558==value.text','previewGeneration558==a.generation','previewTab558==tab558.id','await a.generateVideo443(jobs,plan.$2,sink559:plan.$1,label559:plan.$3)','ProductionStatus.succeeded','videoTemplate559'):
   self.assertIn(marker,d)
  self.assertIn('sink559:sinks.single.key as String',p);self.assertIn('sink559:sink559,label559:label559',p)
  self.assertIn('mediaPreviews559[k]',w);self.assertIn('GeneratedAudioPreview470',m);self.assertIn('GeneratedVideoPreview445',m);self.assertIn('TickerMode.of(context)',m)
 def test_runtime_guards_and_native_model_paths(self):
  s=text('comfy_upstream_service479.dart');d=text('generation_docks.dart')
  self.assertEqual(s.count("environmentTasks.active=='ai.comfy.library559'||environmentTasks.active==comfyModelsEnvironment478"),3)
  for marker in ('importLocalLlamaModel(context)','setupWhisperModel(context)','importLocalDiffusionModel(context)','acquireComfyModels478(context,source)'):
   self.assertIn(marker,d)
if __name__=='__main__':unittest.main(verbosity=2)
