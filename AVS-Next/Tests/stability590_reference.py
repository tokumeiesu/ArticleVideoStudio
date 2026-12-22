"""Host-side source wiring and independent fixtures; no Flutter runtime claims."""
from pathlib import Path
import unittest, base64, random
L=Path(__file__).resolve().parents[1]/'Flutter/lib'
def src(name):return (L/name).read_text(encoding='utf8')
class Stability590(unittest.TestCase):
 def test_picker_is_external_and_cancellable(self):
  p=src('responsive_file_picker590.dart');m=src('main.dart');b=src('pool_import454.dart')
  for token in ('Process.start(executable','-STA','-EncodedCommand','process.kill()','[Text.Encoding]::UTF8','if(!Platform.isWindows)'):
   self.assertIn(token,p)
  self.assertIn('batch.cancelPicker590=cancel',m);self.assertIn('cancelPicker590?.call()',b)
  for name in ['C:\\素材\\重音テト.mid','D:\\資料 (新)\\🎵.wav','C:\\a & b\\音声.wav']:
   self.assertEqual(base64.b64decode(base64.b64encode(name.encode())).decode(),name)
 def test_preview_header(self):
  p=src('play_view_dock.dart');m=src('main.dart')
  self.assertIn("name=='プレイビュー'?previewChrome590(name).header()",m)
  self.assertIn("'プレイビュー','音楽トランスポート'",src('wide_dock_toolbar.dart'))
  self.assertIn('if(widget.chrome==null)SizedBox',p);self.assertIn('WideDockToolbar(controls:[',p)
  self.assertNotIn('SizedBox(height:44,child:Stack',p)
  self.assertIn('onSelectRange:',p);self.assertIn('moveId:inspect||painting||rangeMode?null:movable',p)
 def test_project_and_scene(self):
  m=src('main.dart');d=src('modeling_docks.dart');s=src('modeling_scene.dart')
  self.assertEqual(m.count("icon(Icons.folder_open_outlined,'プロジェクトを開く',busy?null:load)"),2)
  self.assertIn('pickFiles590(project:true)',m)
  startup=m.split('void scheduleModelingStartup()',1)[1].split('void createModelingPrimitive',1)[0]
  self.assertIn("'folder_kind':'scene'",startup);self.assertNotIn("createModelingPrimitive(",startup)
  select=d.split('void selectAux(',1)[1].split('Widget cameraRow',1)[0];self.assertNotIn('_sceneActive=true',select)
  aux=s.split('else if(widget.auxiliary!=null',1)[1].split('void changeScene',1)[0];self.assertNotIn('scene=true',aux);self.assertNotIn('camera=false',aux)
 def test_midi_notice_and_conflict(self):
  m=src('midi_docks.dart');self.assertIn('midiConflict590(notes,singing:',m);self.assertIn('notice590.isNotEmpty?notice590:writing?',m)
  self.assertNotIn("SnackBar(content:Text('MIDI: $e'))",m)
  # independent pairwise oracle vs sorted interval check on monophonic score
  rng=random.Random(590)
  for _ in range(1500):
   spans=[(rng.randrange(120),rng.randrange(1,25)) for _ in range(rng.randrange(1,10))];spans.sort()
   pair=any(a<d+c and c<a+b for i,(a,b) in enumerate(spans) for c,d in spans[i+1:])
   adjacent=any(a+b>c for (a,b),(c,d) in zip(spans,spans[1:]));self.assertEqual(pair,adjacent)
if __name__=='__main__':unittest.main(verbosity=2)
