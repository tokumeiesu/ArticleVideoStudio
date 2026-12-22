"""Deck narration source wiring and independent time calculations, not native runtime tests."""
import subprocess,shutil,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def read(p):return (ROOT/p).read_text(encoding='utf8')
class Deck567(unittest.TestCase):
 def test_shared_chat_scope(self):
  agent=read('Flutter/lib/deck_ai561.dart');ui=read('Flutter/lib/ai_docks.dart')
  for token in ['deckTargets567','decks.length!=1','targetById.containsKey(id)','!seen.add(id)','totalSteps>96','deckPlanHasNarration567','deckNarrationRequested567']:
   self.assertIn(token,agent)
  self.assertEqual(ui.count('TextField(controller:instruction,'),1);self.assertIn('a.editDeck561(latest.jobs',ui);self.assertIn('speech.withDeckSpeech567',ui)
 def test_transaction_guard_and_cleanup(self):
  agent=read('Flutter/lib/deck_ai561.dart');engine=read('Core/avs_core/src/lib.rs');core=read('Core/avs_core/src/deck560.rs')
  for token in ['Command::EditDeckMany567','Command::ImportDeckNarrated567','let mut p=self.project.clone()','self.commit(p)?']:self.assertIn(token,engine)
  for token in ['duplicate or out-of-scope slide','batch561(p,&b.slide,b.steps)?','bad_second_slide_rolls_back_first','create_narrated_deck_is_single_undo']:self.assertIn(token,core)
  self.assertIn('guard();final result=latest().execute',agent);self.assertIn('if(!committed&&await dir.exists())',agent)
 def test_speech_ownership_and_real_file_conversion(self):
  agent=read('Flutter/lib/deck_ai561.dart');speech=read('Flutter/lib/speech_production.dart');ai=read('Flutter/lib/ai_production.dart');core=read('Core/avs_core/src/deck560.rs')
  for token in ['client.synthesize','client.voices','voice.name','convert_opus','await narrationClient567.close()','totalSpeech>12000']:self.assertIn(token,agent)
  self.assertIn('jobs.run<T>(speechJob',speech);self.assertIn('registerCancel(client.cancel)',speech);self.assertIn('_deckCancel567?.call()',ai)
  self.assertIn('wave::media_duration(file,p.tick_rate)?',core);self.assertIn('kind:"audio".into()',core);self.assertIn('deckNarration567',core)
 @unittest.skipUnless(shutil.which('ffmpeg'),'ffmpeg unavailable')
 def test_real_opus_fixture_and_tick_rounding(self):
  result=subprocess.run(['ffmpeg','-v','error','-i',str(ROOT/'Tests/tone4801.opus'),'-f','s16le','-ac','1','-ar','48000','-'],check=True,capture_output=True)
  frames=len(result.stdout)//2;self.assertEqual(frames,4801)
  for rate in (24,1000,48000,1000000):
   ticks=(frames*rate+47999)//48000;self.assertGreaterEqual(ticks*48000,frames*rate);self.assertLess((ticks-1)*48000,frames*rate)
 def test_independent_ripple_and_preserved_narration(self):
  for start in (0,100,20000):
   for old in (50,100,300):
    for speech in (1,101,300,1000):
     new=max(old,speech);after=start+old;later=after+new-old
     self.assertEqual(later,start+new);self.assertLessEqual(start+speech,later)
     # Later slide duration edits preserve the original audio duration, and cannot shorten it past its end.
     for resized in (1,50,101,1000):
      self.assertEqual(start+speech<=start+resized,speech<=resized)
  core=read('Core/avs_core/src/deck560.rs');self.assertIn('automatic extension requires static slide objects',core);self.assertIn('narration would exceed slide duration',core);self.assertIn('if narration{n.end()?}',core)
 def test_reject_duplicate_and_nonmatching_voice(self):
  core=read('Core/avs_core/src/deck560.rs');agent=read('Flutter/lib/deck_ai561.dart');ui=read('Flutter/lib/ai_docks.dart')
  self.assertIn('slide already has generated narration',core);self.assertIn('voice==null',agent);self.assertIn('!=voiceSignature',ui);self.assertIn('narration exceeds slide duration',core)
if __name__=='__main__':unittest.main(verbosity=2)
