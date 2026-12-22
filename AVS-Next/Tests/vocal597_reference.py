"""Source wiring + independent coordinate reference; not Dart/Rust execution."""
import unittest, random
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text(encoding='utf-8')
class Vocal597(unittest.TestCase):
 def test_load_preserves_only_matching_render(self):
  s=read('Core/avs_core/src/lib.rs');restore=s[s.index('    fn replace('):s.index('    fn copy_selection(')]
  self.assertIn('daw_freeze::verify_source(a,r)',restore);self.assertIn('recovery_reason=Some(e)',restore);self.assertIn('is_file()',restore);self.assertIn('asset_meta(a).insert(daw_freeze::KEY.into()',restore)
  edits=s[s.index('Command::EditMidiPlacement{id,path,notes,program,expected_revision}=>'):s.index('Command::PublishSpeech{clips,parent,start,gap_ms,expected_revision,expected_tick}=>')]
  self.assertIn('preserve_asset_label',edits);self.assertNotIn('daw_freeze::KEY.into()',edits)
  self.assertIn('playback.run(Command::Load{project:serde_json::from_value(saved).unwrap()})',s)
  self.assertIn('loadedAssets[a[\'id\']]?[\'legacy\']?[\'midi_plugin_render_v1\']==null',read('Flutter/lib/audio_preview.dart'))
 def test_autosave_is_project_owned_and_serialized(self):
  s=read('Flutter/lib/main.dart');self.assertIn('pendingProjectSave597=(data:project,path:projectPath,recovery:recovery,epoch:session!.projectEpoch454)',s);self.assertIn('projectWriteTail597.then',s);self.assertIn("if(cmd['op']=='set_midi_plugin_render')flushProjectSave597()",s);self.assertIn('if(replacing)flushProjectSave597()',s);self.assertIn('flushProjectSave597();await projectWriteTail597',s);self.assertIn('recoveryName597=null',s);self.assertIn('tmp.rename(file.path)',s);self.assertIn('backup.copy(file.path)',s)
 def test_automatic_only_and_no_lanes(self):
  d=read('Flutter/lib/midi_docks.dart');q=read('Flutter/lib/vocal_queue586.dart');r=read('Flutter/lib/daw_runtime.dart')
  for v in ['歌唱音源を再生成','velocityH','VocalWaveLane587',"text('強さ'"]:self.assertNotIn(v,d)
  self.assertNotIn('void retry(',q);self.assertIn("t.asset['legacy']?['midi_plugin_render_v1']==null",q);self.assertIn('IgnorePointer(child:VocalWaveOverlay597',d);self.assertIn('Color(0xff858585)',d);self.assertIn('top-pitch+1.7',d);self.assertIn('再生停止後に自動反映',r)
 def test_wave_bounds_reference(self):
  rng=random.Random(597)
  for _ in range(3000):
   base=rng.randrange(0,10000);span=rng.randrange(1,8000);a=rng.randrange(0,18000);b=a+rng.randrange(1,2500);lo=max(a,base);hi=min(b,base+span);width=rng.uniform(1,4000)
   if hi<=lo:continue
   start=rng.uniform(lo,hi);end=rng.uniform(start,hi);x=(start-base)*width/span;right=(end-base)*width/span
   self.assertTrue(-1e-9<=x<=right<=width+1e-9)
   row=rng.uniform(8,60);amp=rng.randrange(256)/255*row*.55;middle=1.7*row;self.assertGreaterEqual(middle-amp,row)
if __name__=='__main__':unittest.main(verbosity=2)
