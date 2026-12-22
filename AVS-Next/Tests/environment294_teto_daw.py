"""Real legacy score conversion and source-contract checks; not Dart/Rust compilation."""
import base64,json,pathlib,runpy,struct,unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
F=runpy.run_path(str(ROOT/'Tests/environment293_teto_score_export.py'));M=F['M'];PLAN=F['PLAN']
class Score(unittest.TestCase):
 def test_fixture_is_exact_export(self):
  result=M.export_score(PLAN)
  self.assertEqual(base64.b64decode(result['midi']),(ROOT/'Tests/teto294_draft.mid').read_bytes())
  self.assertEqual(result['score']['notes'][1]['start'],210);self.assertEqual(result['length'],630);self.assertFalse(result['renderer_verified'])
 def test_parameter_changes_reach_real_conversion(self):
  phrases=[{'accent':1,'moras':[{'text':'ア','vowel':'a'},{'text':'ナ','vowel':'a'}]}]
  a=M.score(phrases,1,0,1,1);b=M.score(phrases,2,.15,2,.5)
  self.assertLess(b['length'],a['length']);self.assertGreater(b['segments'][0]['tone'],a['segments'][0]['tone']);self.assertEqual(b['volume'],.5)
  result=M.export_score(b);self.assertEqual([n['lyric'] for n in result['lyrics']],['あ','な']);self.assertEqual(result['volume'],.5)
 def test_legacy_plan_roundtrip(self):
  r=M.export_score(PLAN);draft,lyrics=M.draft_from_plan(r['legacy_plan']);self.assertEqual((draft,lyrics),(r['score'],r['lyrics']));self.assertEqual([n['Lyric'] for n in r['legacy_plan']],['あ','R','な','R']);self.assertEqual(sum(n['Length'] for n in r['legacy_plan']),630)
 def test_no_render_claim(self):
  self.assertFalse(M.export_score(PLAN)['renderer_verified']);self.assertFalse(json.loads(M.dispatch('{"op":"synthesize"}'))['ok'])
 def test_legacy_converter_bounds(self):
  for p in [dict(PLAN,segments=[dict(PLAN['segments'][0],length=9)],length=9),dict(PLAN,segments=[dict(PLAN['segments'][0],tone=97)],length=120),dict(PLAN,segments=[dict(PLAN['segments'][0],lyric='r')],length=120)]:
   with self.assertRaises(ValueError):M.export_score(p)
class SourceContract(unittest.TestCase):
 def test_export_confirmation_and_parameter_wiring(self):
  s=(ROOT/'Flutter/lib/bundled_teto_preparation.dart').read_text();self.assertIn('speed:speed,pitch:pitch,intonation:intonation,volume:volume',s);self.assertIn('if(insert==true&&publish!=null&&context.mounted)',s);self.assertIn("await publish(result['midi'] as Uint8List)",s);self.assertIn('譜面は保存済み・DAW配置失敗',s);self.assertIn("jsonEncode(r['legacy_plan'])",s);self.assertIn('plan.json',s)
 def test_publication_guards(self):
  s=(ROOT/'Flutter/lib/midi_docks.dart').read_text();h=s.split('Future<void> createMobileTetoDraft',1)[1].split('class InstrumentBrowserDock',1)[0]
  for token in ("latest.snapshot['revision']!=revision","latest.snapshot['tick']!=at",'latest.transport.running','latest.transfers.editable(parent)',"'op':'publish_teto_score'","'parent':parent","'expected_revision':revision","'expected_tick':at",'if(!committed&&await dir.exists())'):
   self.assertIn(token,h)
  self.assertLess(h.index('await file.writeAsBytes'),h.index('final latest=current();latest.execute'));self.assertLess(h.index('latest.execute'),h.index('committed=true'))
 def test_core_routes_existing_transaction(self):
  s=(ROOT/'Core/avs_core/src/lib.rs').read_text();h=s.split('Command::PublishTetoScore{',1)[1].split('Command::PublishDawMidiRecording{',1)[0]
  for token in ('expected_revision==self.revision','expected_tick==self.tick','start==expected_tick','score.validate_teto_draft()?','!l.locked&&!l.loop_enabled','p.placement_range(&parent,&lane,start,duration)?','selected=Some(id)'):
   self.assertIn(token,h)
  self.assertNotIn('daw_midi_recording',h);self.assertIn('midi_voice_provider',h)
  midi=(ROOT/'Core/avs_core/src/midi.rs').read_text();self.assertIn('Teto draft must be monophonic',midi);self.assertIn('Teto draft lyric/note',midi)
 def test_recovery_preserves_before_activation(self):
  s=(ROOT/'Flutter/lib/bundled_teto_preparation.dart').read_text();h=s.split('Future<bool> setupMobileTetoBank',1)[1].split('Future<Map<String,dynamic>> prepareMobileTetoScore',1)[0]
  self.assertIn('on FormatException',h);self.assertIn('official-recovery-',h);self.assertIn('backup=await active.rename',h);self.assertIn('if(backup!=null)await backup.rename(active.path)',h)
  self.assertLess(h.index('await _prepareTree(file,stage'),h.index('backup=await active.rename'));self.assertLess(h.index('backup=await active.rename'),h.index('await stage.rename(active.path)'))
  self.assertIn('followLinks:false',s.split('Future<Map<String,dynamic>> _verifiedBankReceipt',1)[1].split('Future<bool> setupMobileTetoBank',1)[0])
if __name__=='__main__':unittest.main(verbosity=2)
