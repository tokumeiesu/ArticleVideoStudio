"""Run actual existing Python graph compiler; check integration wiring (not native/UI execution)."""
import importlib.util,json,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
read=lambda name:(ROOT/name).read_text(encoding='utf-8')
spec=importlib.util.spec_from_file_location('workflow435',ROOT/'Flutter/assets/ai_runtime/workflow.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
class GenerationAgent(unittest.TestCase):
 def test_runtime_graph(self):
  def node(kind,**inputs):return dict(class_type=kind,inputs=inputs)
  graph={'n1':node('CheckpointLoaderSimple',ckpt_name='v1-5-pruned-emaonly-fp16.safetensors'),'n2':node('CLIPTextEncode',text='青い空',clip=['n1',1]),'n3':node('CLIPTextEncode',text='',clip=['n1',1]),'n4':node('EmptyLatentImage',width=512,height=512,batch_size=1),'n5':node('KSampler',model=['n1',0],positive=['n2',0],negative=['n3',0],latent_image=['n4',0],seed=42,steps=20,cfg=6.5,sampler_name='euler_ancestral',scheduler='karras',denoise=1.0),'n6':node('VAEDecode',samples=['n5',0],vae=['n1',2]),'n7':node('SaveImage',images=['n6',0],filename_prefix='AVS')}
  compiled=module.compile_graph(json.dumps(graph,ensure_ascii=False));self.assertEqual(compiled['prompt'],'青い空');self.assertEqual(compiled['seed'],42);self.assertEqual(compiled['width'],512)
  graph['n6']['inputs']['vae']=['n1',0]
  with self.assertRaises(ValueError):module.compile_graph(json.dumps(graph))
 def test_wiring(self):
  ui=read('Flutter/lib/generation_docks.dart');reg=read('Flutter/lib/dock_registry.dart');core=read('Core/avs_core/src/lib.rs');main=read('Flutter/lib/main.dart');agent=read('Flutter/lib/video_agent435.dart');chat=read('Flutter/lib/ai_docks.dart');cache=read('Flutter/lib/strip_cache_budget435.dart')
  self.assertIn("'ComfyUI互換':DockRegistration.module",reg);self.assertIn('WorkflowCanvas435(controller:workflow',ui);self.assertIn('Draggable<GeneratedImageDrag435>',ui)
  self.assertIn('registerGenerated435(data.image',main);self.assertIn('generated image would overlap a clip',core);self.assertIn('generated_drop_is_atomic_and_undoable',core)
  self.assertIn('current.execute(plan.command)',chat);self.assertIn('current.snapshot[\'revision\']==plan.revision',chat);self.assertIn('autoApply=false',chat);self.assertIn("default:throw const FormatException('未対応の編集操作')",agent)
  self.assertIn('utf8.encode(transcriptSrt(segments))',ui);self.assertIn('followLinks:false',cache);self.assertIn('limitBytes=1024*1024*1024',cache)
if __name__=='__main__':unittest.main()
