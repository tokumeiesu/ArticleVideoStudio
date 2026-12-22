"""Source integration guards; widget and codec behavior needs Flutter SDK."""
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[1]/'Flutter/lib'
def read(name):return (ROOT/name).read_text(encoding='utf8')
class Workspace558(unittest.TestCase):
 def test_tab_isolation(self):
  s=read('generation_docks.dart')
  for t in ('captureTab558();restoreTab558(index)','clearCatalog467();workflow.text=t.graph','savedPositions:tab558.positions','savedGroups:tab558.groups','tabs:tabBar558(nativeRunEnabled','tab558.positions.clear();tab558.groups.clear()'):
   self.assertIn(t,s)
 def test_preview_identity(self):
  s=read('generation_docks.dart');a=read('ai_production.dart')
  for t in ('previewGraph558==value.text','previewTab558==tab558.id','previewGeneration558==a.generation','previewIds558.contains(image.promptId)','ProductionStatus.succeeded','image.sink558!'):
   self.assertIn(t,s)
  self.assertIn("sink558:o['node']",a);self.assertIn("sink558:row['node']",a);self.assertIn('sink558:workflowSink558',a)
 def test_selection_and_minimap(self):
  s=read('workflow_canvas435.dart')
  for t in ('selection.toSet()','HardwareKeyboard.instance.isShiftPressed','disconnect467(e.value','checkGraph435(g,widget.catalog)','focus.hasPrimaryFocus','groupRect558','moveGroup558','camera.toScene','_mapMove558(d.localPosition'):
   self.assertIn(t,s)
 def test_visual_codec_is_explicit_and_fail_closed(self):
  s=read('comfy_visual558.dart')
  for t in ('raw[\'version\']!=0.4','n[\'mode\']!=0','fields==null','value!=\'fixed\'','リンク型不一致','checkGraph435(graph)','decodeComfyVisual558(text);return text'):
   self.assertIn(t,s)
 def test_history_and_libraries(self):
  s=read('production_jobs.dart');d=read('generation_docks.dart');w=read('comfy_workspace557.dart')
  self.assertIn('if(!value.active){_history558.add(value)',s);self.assertIn('_history558.length>100',s)
  self.assertIn('s.jobs.history558.where',d);self.assertIn('ComfyNodeLibrary558',w);self.assertIn('acquireComfyModels478(context,source)',d)
if __name__=='__main__':unittest.main(verbosity=2)
