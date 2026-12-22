"""Source wiring and independent receipt fixture checks, not SDK execution."""
from pathlib import Path
import unittest, tempfile, os, sys, runpy
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text(encoding='utf-8')
class Contracts(unittest.TestCase):
 def test_shared_preview_stage(self):
  rust=read('Core/avs_core/src/video_agent436.rs');session=read('Flutter/lib/project_session.dart');production=read('Flutter/lib/ai_production.dart');dock=read('Flutter/lib/ai_docks.dart')
  self.assertEqual(rust.count('stage_plan(e,steps,revision,tick)?'),3) # apply, structural preview, frame review
  self.assertEqual(rust.count('e.commit(stage.project)?'),1)
  preview=session.split('Json previewVideoAgent437',1)[1].split('Json sceneViewFit',1)[0]
  self.assertNotIn('_state=',preview);self.assertIn('_invoke',preview)
  self.assertIn('attempt<2',production);self.assertIn('on ProductionCancelled{rethrow;}',production);self.assertIn('preview?.call(plan)',production);self.assertIn('now.transfers.previewVideoAgent437',dock)
 def test_subtitle_edit_keeps_shared_original(self):
  rust=read('Core/avs_core/src/subtitles436.rs');ui=read('Flutter/lib/subtitles436.dart')
  self.assertIn('a.id=p.id("asset")?',rust);self.assertIn('p.assets.push(a)',rust);self.assertIn('raster::validate_png(&path)?==[1280,720]',rust)
  self.assertIn('renderSubtitle437(text,path)',ui);self.assertIn("'op':'edit_subtitle437'",ui);self.assertIn('if(!committed&&await dir.exists())',ui)
 def test_real_receipt_format(self):
  # Real Python stat receipt format, projected to Dart's millisecond resolution.
  with tempfile.TemporaryDirectory() as tmp:
   p=Path(tmp)/'x.vvm';p.write_bytes(b'voicepack');st=p.stat();pin='a'*64;raw=f'{pin}:{st.st_size}:{st.st_mtime_ns}'
   def matches(text,size,ms):
    try:a,b,c=text.split(':');return a==pin and int(b)==size and int(c)>=0 and int(c)//1000000==ms
    except ValueError:return False
   self.assertTrue(matches(raw,st.st_size,st.st_mtime_ns//1000000));self.assertFalse(matches(raw,st.st_size+1,st.st_mtime_ns//1000000));self.assertFalse(matches(raw,st.st_size,st.st_mtime_ns//1000000+1))
  dart=read('Flutter/lib/voice_pack433.dart');self.assertIn('desktopVoiceReceipt437',dart);self.assertIn('導入記録あり・実行時に再検査',dart);self.assertIn('voicePackReceipts437()',dart)
if __name__=='__main__':unittest.main()
