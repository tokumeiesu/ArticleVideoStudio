"""Host reference math and source wiring only; Flutter/Rust tests run with SDKs."""
import unittest,random,math
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(path):return (R/path).read_text(encoding='utf-8')
class Reference(unittest.TestCase):
 def test_inverse_source_time(self):
  rng=random.Random(436)
  for _ in range(2000):
   d=rng.randint(1,100000000);a=rng.uniform(.125,8);b=rng.uniform(.125,8);source_in=rng.randint(0,1000000);t=rng.uniform(0,d)
   f=lambda x:x*(a+(b-a)*x/(2*d))
   target=source_in+f(t)-source_in;lo,hi=0.,float(d)
   for _ in range(48):
    m=(lo+hi)/2
    if f(m)<target:lo=m
    else:hi=m
   self.assertLess(abs((lo+hi)/2-t),1e-5)
 def test_boundaries_and_wiring(self):
  graph=read('Flutter/lib/workflow_canvas435.dart');agent=read('Core/avs_core/src/video_agent436.rs');subs=read('Core/avs_core/src/subtitles436.rs');ui=read('Flutter/lib/generation_docks.dart');core=read('Core/avs_core/src/lib.rs')
  for t in ['Draggable<_Port436>','DragTarget<_Port436>','decodeWorkflowLayout436','checkGraph435(g,widget.catalog)']:self.assertIn(t,graph)
  self.assertIn('stage.run(command)?;',agent);self.assertIn('e.commit(stage.project)?;',agent);self.assertEqual(agent.count('e.commit(stage.project)'),1);self.assertIn('e.selection.contains(&id)',agent)
  self.assertIn('clip_media430::map',subs);self.assertIn('p.lanes.insert(0',subs);self.assertIn('raster::validate_png',subs);self.assertIn('publishSubtitles436(context',ui);self.assertIn('Command::PublishSubtitles436',core)
if __name__=='__main__':unittest.main()
