"""Source integration checks; Flutter layout/gestures need the Flutter SDK."""
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[1]/'Flutter/lib'
def read(name):return (ROOT/name).read_text(encoding='utf8')
class Workspace557(unittest.TestCase):
 def test_canvas_is_not_in_settings_scroll(self):
  dock=read('generation_docks.dart');shell=read('comfy_workspace557.dart');canvas=read('workflow_canvas435.dart')
  self.assertIn('return ComfyWorkspace557(',dock)
  self.assertIn('fillViewport:true',dock)
  self.assertIn('IndexedStack(index: official ? 1 : 0',shell)
  self.assertIn('TickerMode(enabled:!official&&panel!=3,child:widget.nativeCanvas)',shell)
  self.assertIn('children: contents',shell)
  self.assertIn('if(widget.fillViewport)Expanded(child:content)',canvas)
  self.assertIn('if(inspector557)Positioned',canvas)
 def test_execution_paths_are_still_real(self):
  dock=read('generation_docks.dart')
  for text in ('a.validateInternalWorkflow(latest.jobs,w,n,p)', 'await a.executePrivateGraph(latest.jobs,request)', 'await a.generateDiffusion(DockServices.of(context).jobs,request,workflow468:true,workflowSink558:', 'await a.generateDiffusionBatch(DockServices.of(context).jobs,plan)', 'stop:()=>s.jobs.cancel(comfyJob)', 'approveWheelCode(context,lock', 'prepareTorchGraph(context,graph', 'prepareNumpyGraph(context,graph', 'workflow.text!=original', 'a.generation!=generation'):
   self.assertIn(text,dock)
  self.assertIn('ComfyRunRoute557.invalid=>null',dock)
 def test_official_uses_original_backend_and_view(self):
  dock=read('generation_docks.dart');view=read('comfy_frontend_preview482.dart');shell=read('comfy_workspace557.dart')
  for text in ('await host.verifyPreview555()', 'await probeComfyBackend483(uri)', 'MobileComfySession508()', 'await showDialog<bool>', 'final webview=_view==null?null:IgnorePointer', 'Expanded(child:webview)', 'ComfyOutputPanel510', 'Visibility(visible:_history557,maintainState:true'):
   self.assertIn(text,view)
  self.assertIn('fillWorkspace:true',dock);self.assertIn('if (official) widget.officialCanvas else const SizedBox.shrink()',shell)
  self.assertIn('公式GUIを閉じ、内蔵公式セッションの停止を要求',shell)
 def test_node_editing_and_file_contract(self):
  canvas=read('workflow_canvas435.dart')
  for text in ('checkGraph435(g,widget.catalog)', 'widget.controller.text=jsonEncode(g)', 'positions.putIfAbsent', '_layoutNewNodes557', '_inline557(g,k,entry)', 'onFieldSubmitted', 'onSecondaryTapUp', 'loadApi557', 'saveApi557', 'encodeWorkflowLayout436', 'decodeWorkflowLayout436', 'widget.controller.text!=before', '_Overview557', '_fit557', 'socketOptions435(latest,id,input,widget.catalog)'):
   self.assertIn(text,canvas)
 def test_controls_and_outputs_preserved(self):
  dock=read('generation_docks.dart');shell=read('comfy_workspace557.dart')
  for text in ('ComfyUpstreamControl479()', 'ComfyRegistryControl485', 'acquireComfyModels478', 'setupTorchWheelBundle', 'updateTorchWheelBundle478', 'customCatalog466', 'WorkflowPresetDialog469', 'GeneratedAudioPreview470', 'Draggable<GeneratedImageDrag435>', 'registerGeneratedAudio470', 'registerGenerated!', 'API JSON（詳細編集）'):
   self.assertIn(text,dock)
  for text in ('widget.templates','widget.settings','widget.advanced','widget.results','widget.runActions'):
   self.assertIn(text,shell)
if __name__=='__main__':unittest.main(verbosity=2)
