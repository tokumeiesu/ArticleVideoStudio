"""Static integration contract for the node-dock preset popup (not a Flutter run)."""
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[1]/'Flutter/lib'
class Contract(unittest.TestCase):
 def test_node_dock_entry(self):
  dock=(ROOT/'generation_docks.dart').read_text()
  self.assertIn('Widget buildComfyCompatDock(String id)=>const ImageGenerationDock(graphMode:true)',dock)
  block=dock.split('if(widget.graphMode){',1)[1].split('return ListView(padding:',1)[0]
  shell=(ROOT/'comfy_workspace557.dart').read_text()
  self.assertIn("ValueKey('comfy-preset-open469')",shell)
  self.assertIn('preset:preset.onPressed',block)
  self.assertIn('onPressed: widget.preset',shell)
  self.assertLess(block.index('showDialog<WorkflowPreset468>'),block.index('WorkflowCanvas435(controller:workflow'))
  self.assertIn('if(preset==null||!canEdit())return;',block)
  self.assertIn('workflow.text=preset.graph',block)
  self.assertIn('clearCatalog467()',block)
  self.assertIn('canvasRevision469++',block)
  self.assertIn('key:ValueKey(canvasRevision469)',block)
  self.assertIn('fillViewport:true',block)
  self.assertIn("ExpansionTile(title:const Text('API JSON（詳細編集）')",block)
  self.assertNotIn('WorkflowPresetPanel468',dock)
 def test_modal_inert_storage(self):
  store=(ROOT/'workflow_presets468.dart').read_text()
  self.assertIn('class WorkflowPresetDialog469 extends StatefulWidget',store)
  self.assertIn('child:Dialog(',store)
  self.assertIn('Navigator.of(context).pop(entry.$2)',store)
  self.assertIn('await target.save(p)',store)
  self.assertIn('await target.remove(entry.$1)',store)
  self.assertIn('/ComfyPresets',store)
  self.assertIn("'schema':1",store)
  self.assertNotIn('generateDiffusion',store)
  self.assertNotIn('PrivateWorkflowJob',store)
  canvas=(ROOT/'workflow_canvas435.dart').read_text()
  self.assertIn('height:widget.viewportHeight',canvas)
  self.assertIn('bool get wantKeepAlive=>true',canvas)
if __name__=='__main__':unittest.main()
