"""Independent geometry and source integration checks (no Rust/Flutter runtime)."""
from pathlib import Path
import re,math,random,unittest
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
def edge(sx,sy,rot,dx,dy):
 c,s=math.cos(rot),math.sin(rot);u=c*dx+s*dy;v=-s*dx+c*dy;q=max(abs(u)/(sx*16/9/2),abs(v)/(sy/2));return (dx/q,dy/q) if q else (0,0)
class Deck573(unittest.TestCase):
 def test_new_shapes_distinct_and_mapped(self):
  rust=read('Core/avs_core/src/vector.rs');dart=read('Flutter/lib/vector_editor.dart');imp=read('Flutter/lib/deck_import560.dart');ai=read('Flutter/lib/deck_ai561.dart');gallery=read('Flutter/lib/deck_shapes564.dart')
  for name,preset in [('rounded_rectangle','roundRect'),('heart','heart'),('frame','frame'),('math_minus','mathMinus'),('quad_arrow','quadArrow'),('flowchart_document','flowChartDocument'),('wave','wave')]:
   self.assertIn(f"'{preset}':'{name}'",imp);self.assertIn(name,ai);self.assertIn(name,gallery);self.assertIn(f"'{name}'=>const [",dart);self.assertIn('Kind::'+''.join(x.title() for x in name.split('_'))+'=>polygon562',rust)
  self.assertIn('Offset(0.0,0.35)',dart)
 def test_link_scope_revision_and_undo_route(self):
  core=read('Core/avs_core/src/deck_connector573.rs');engine=read('Core/avs_core/src/lib.rs');ui=read('Flutter/lib/deck_dock560.dart');self.assertIn('a!=b&&a!=id&&b!=id',core);self.assertIn('target.parent.as_deref()==Some(parent)',core);self.assertIn('p.editable(id)?',core);self.assertIn('Command::SetDeckConnector573',engine);self.assertIn('expected_revision==self.revision',engine);self.assertIn('self.commit(p)?',engine);self.assertIn("'op':'set_deck_connector573'",ui);self.assertIn('link==null?',ui)
 def test_shared_pose_and_copy(self):
  preview=read('Core/avs_core/src/preview.rs');core=read('Core/avs_core/src/deck_connector573.rs');self.assertIn('deck_connector573::apply(project,&mut plan)',preview);self.assertIn('folder_pose::evaluate(n,pose,local)',preview);self.assertIn('ap!=bp||ap!=v.parents.first().copied()',core);self.assertIn('at.opacity<=0.||bt.opacity<=0.',core);self.assertIn('map.get(a),map.get(b)',core);self.assertIn('_=>Value::Null',core)
  for f in ['deck560.rs','folder_asset.rs','lib.rs']:self.assertIn('deck_connector573::remap(',read('Core/avs_core/src/'+f))
 def test_rotated_box_edge_reference(self):
  rng=random.Random(573)
  for _ in range(2500):
   sx,sy=rng.uniform(.05,4),rng.uniform(.05,4);a=rng.uniform(-math.pi,math.pi);dx,dy=rng.uniform(-1,1),rng.uniform(-1,1);x,y=edge(sx,sy,a,dx,dy);c,s=math.cos(a),math.sin(a);u,v=c*x+s*y,-s*x+c*y;self.assertAlmostEqual(max(abs(u)/(sx*16/9/2),abs(v)/(sy/2)),1.,places=9);self.assertAlmostEqual(x*dy-y*dx,0.,places=9)
 def test_handle_shared_local_axes_and_release(self):
  dart=read('Flutter/lib/vector_editor.dart');pane=read('Flutter/lib/deck_connector573.dart');dock=read('Flutter/lib/deck_dock560.dart');self.assertIn('vectorAdjustmentDelta573',dart);self.assertIn('draggingAdjustment573',dart);self.assertIn('vectorAdjustmentDelta573(widget.kind',pane);self.assertIn('startRevision==widget.revision&&startEpoch==widget.epoch',pane);self.assertIn('onPanCancel:()=>setState(()=>draft=null)',pane);self.assertIn('DeckAdjustHandle573',dock);self.assertIn("'adjust564':v",dock);self.assertIn('updateRecipe(object[',dock)
if __name__=='__main__':unittest.main(verbosity=2)
