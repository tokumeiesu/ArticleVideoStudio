"""Integration source assertions and independent math fixtures; no native execution."""
import math,random,unittest
from pathlib import Path
root=Path(__file__).resolve().parents[1]
read=lambda path:(root/path).read_text(encoding='utf8')
class SharedTimeline(unittest.TestCase):
 def test_wiring(self):
  core=read('Core/avs_core/src/lib.rs');wave=read('Core/avs_core/src/wave.rs');view=read('Core/avs_core/src/preview.rs');main=read('Flutter/lib/main.dart');media=read('Flutter/lib/timeline_media430.dart');transfer=read('Flutter/lib/project_transfer.dart');play=read('Flutter/lib/play_view_dock.dart');paint=read('Flutter/lib/composite_paint.dart')
  for word in ['SetClipMedia','SeparateVideoAudio','InspectClipStrip','new_lane:bool','clip_media430::segment'] : self.assertIn(word,core)
  for word in ['clip_media430::gain','clip_media430::map','clip_media430::audio_disabled','inspect_clip_strip']: self.assertIn(word,wave)
  self.assertIn('clip_media430::source_tick',view);self.assertIn('clip_media430::gain',view)
  for word in ['addTransformKey','Icons.arrow_drop_down','TimelineFadeOverlay','TimelineMediaStrip','timelineBelowRows','copyWith(compact:']: self.assertIn(word,main)
  self.assertNotIn('HierarchyDragHandle(',main);self.assertNotIn('FolderTransferDrag',transfer);self.assertNotIn('duplicate_folder',transfer)
  self.assertIn("runAudioJob({...request,'cache_dir':root.path})",media);self.assertIn('showDebugControls:false',play);self.assertIn('await save([stroke],rev,at,widget.frameDuration)',paint)
 def test_ramp_segment_and_fade_reference(self):
  rng=random.Random(430)
  def source(t,d,a,b):return t*(a+(b-a)*t/(2*d))
  def gain(t,d,a,b):return min(1,max(0,min(t/a if a else 1,(d-t)/b if b else 1)))
  for _ in range(2000):
   d=rng.uniform(10,1e6);a=rng.uniform(.125,8);b=rng.uniform(.125,8);l=rng.uniform(0,d/2);h=rng.uniform(d/2,d);t=rng.uniform(l,h)
   sa=a+(b-a)*l/d;sb=a+(b-a)*h/d
   self.assertAlmostEqual(source(t,d,a,b)-source(l,d,a,b),source(t-l,h-l,sa,sb),places=7)
   self.assertAlmostEqual(source(d,d,a,b),d*(a+b)/2,places=7)
   fi=d*.2;fo=d*.2;self.assertEqual(gain(0,d,fi,fo),0);self.assertAlmostEqual(gain(fi/2,d,fi,fo),.5);self.assertEqual(gain(d/2,d,fi,fo),1);self.assertAlmostEqual(gain(d-fo/2,d,fi,fo),.5)
if __name__=='__main__':unittest.main(verbosity=2)
