"""Source-wiring and independent reference checks; no Flutter runtime claim."""
from pathlib import Path
import unittest, math
R=Path(__file__).resolve().parents[1]/'Flutter/lib'
def src(name):return (R/name).read_text()
class Interaction583(unittest.TestCase):
 def test_note_grid(self):
  for ppq in (96,120,480,960):
   for div in (4,8,16,32):
    grid=max(1,math.floor(ppq*4/div+.5))
    self.assertEqual(grid*div,ppq*4)
    for i in range(100):self.assertEqual(math.floor((i*grid+.2*grid)/grid+.5)*grid,i*grid)
  d=src('midi_docks.dart');self.assertIn('midiGrid583(ppq,division)',d);self.assertIn('division:division',d);self.assertIn("final length=math.min(midiGrid583(target.ppq,division)",d);self.assertIn("'length':length,'lyric':voice?",d)
 def test_midi_selection_and_lyric(self):
  d=src('midi_docks.dart');self.assertNotIn("Text('音符を編集')",d);self.assertNotIn('Future<void> editNote',d)
  for t in ('selected=<int>{}','selected.addAll(visible','noteRect(n).intersect(area).overlaps(r)','_InlineLyric583','midi_voice_provider','onSubmitted:(_)=>finish()','edit_midi_placement','latest.asset[\'path\']!=t.asset[\'path\']','!selected.contains(n[\'id\'])'):self.assertIn(t,d)
 def test_preview_selection(self):
  d=src('play_view_dock.dart');r=src('raster_preview.dart');g=src('preview_geometry.dart')
  for t in ('HardwareKeyboard.instance.isControlPressed','selectionIds:','onSelectRange:','moveId:inspect||painting||rangeMode?null:movable'):self.assertIn(t,d)
  self.assertIn('previewRange583(shown,sizes,viewport,r)',r);self.assertIn('bounds.overlaps(range)',g)
 def test_slide_frame_and_stable_ribbon(self):
  d=src('deck_dock560.dart');self.assertNotIn("tooltip:'AI編集ドック'",d);self.assertNotIn("tooltip:'プレイビュー'",d);self.assertNotIn("ribbonGroup561('Design Ideas'",d)
  self.assertNotIn('スライドエディター（DeckCraft風）',src('dock_registry.dart'))
  self.assertIn('height:94,child:Stack',d);self.assertIn('bottom:0,child:IgnorePointer(child:LinearProgressIndicator',d);self.assertNotIn('if(busy||editingText)const LinearProgressIndicator',d)
  self.assertIn('InlineTransformFrame583(geometry:g',d);self.assertIn('enabled:widget.onTransform!=null',d);self.assertIn("'Home':'ホーム'",src('deck_labels583.dart'))
if __name__=='__main__':unittest.main(verbosity=2)
