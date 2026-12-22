"""Independent timing references and wiring checks; not a Rust or Flutter runtime test."""
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def read(p):return (ROOT/p).read_text()
class Motion(unittest.TestCase):
 def test_push_edge_and_continuity(self):
  for length in (1,2,17,500,1000):
   for x,y in ((1,0),(-1,0),(0,1),(0,-1)):
    for tick in range(length+1):
     f=tick/length
     incoming=(x*(1-f),y*(1-f));outgoing=(-x*f,-y*f)
     self.assertAlmostEqual(incoming[0]-outgoing[0],x)
     self.assertAlmostEqual(incoming[1]-outgoing[1],y)
     if tick==0:self.assertEqual(outgoing,(0,0))
     if tick==length:self.assertEqual(incoming,(0,0))
 def test_source_clock_animation(self):
  for start,source,duration,length in ((0,0,5000,500),(100,60,901,250),(99,2,2,1)):
   for exit in (False,True):
    a,b=(duration-1-length,duration-1) if exit else (0,length)
    self.assertTrue(start<=start+a<start+b<start+duration)
    self.assertEqual((source+b)-(source+a),length)
 def test_shared_plan_and_static_export(self):
  core=read('Core/avs_core/src/preview.rs');ui=read('Flutter/lib/deck_dock560.dart');session=read('Flutter/lib/project_session.dart');export=read('Core/avs_core/src/frame_sequence.rs')
  self.assertIn('deck_motion566::push_plan',core);self.assertIn('static_plan566(project,at,render,include_adjustments)',core)
  self.assertIn('render_composite_plan(p,tick)',export);self.assertIn('render_plan(p,tick)',export)
  self.assertIn("'op':'deck_static_at566'",session);self.assertIn('s.playing&&did!=null?scoped(livePlan,did)',ui)
 def test_commands_and_no_overwrite(self):
  core=read('Core/avs_core/src/deck_motion566.rs');main=read('Core/avs_core/src/lib.rs');ui=read('Flutter/lib/deck_dock560.dart')
  for cmd,op in [('SetDeckPush566','set_deck_push566'),('AnimateDeckObject566','animate_deck_object566'),('MorphDeck566','morph_deck566')]:
   self.assertIn('Command::'+cmd,main);self.assertIn("'op':'"+op+"'",ui)
  self.assertIn('n.transform_keys.is_empty()',core);self.assertIn('p.editable(&n.id)?',core);self.assertIn('visual::valid_keys(&result)',core);self.assertIn('Ease::EaseInOut',core)
 def test_unsupported_push_cut(self):
  core=read('Core/avs_core/src/deck_motion566.rs');self.assertIn('plan.len()+outgoing.len()>32',core);self.assertIn('!simple(p,s)||!simple(p,old)',core);self.assertIn('n.end().ok()==Some(s.start)',core);self.assertIn('static_at(s.start-1)',core)
if __name__=='__main__':unittest.main(verbosity=2)
