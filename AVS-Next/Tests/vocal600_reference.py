"""Actual legacy USTX conversion and process-backed cache regression, not synthesis."""
import json,pathlib,runpy,unittest
import vocal595_reference
R=pathlib.Path(__file__).resolve().parents[1]
D=R/'Flutter/assets/daw_runtime'
E={'startCents':-50,'endCents':20,'depthCents':35,'periodMs':180,'lengthPercent':70,'curve':[{'at':0,'cents':-50},{'at':500,'cents':120},{'at':1000,'cents':20}]}
class Vocal600(unittest.TestCase):
 def test_ustx_expression_mapping(self):
  bridge=runpy.run_path(str(D/'score_bridge.py'))['vocal'];convert=runpy.run_path(str(D/'MidiR129a/openutau.py'))['convert']
  score={'ppq':480,'end':960,'tempos':[{'tick':0,'us':500000}],'programs':[0]*16,'notes':[{'id':7,'track':0,'channel':0,'start':0,'length':480,'pitch':60,'velocity':90,'lyric':'あ','expression600':E},{'id':3,'track':0,'channel':0,'start':480,'length':480,'pitch':61,'velocity':90,'lyric':'い'}]}
  config={'singer':'fixture','phonemizer':'JapaneseVCVPhonemizer','source':'fixture','license':'fixture'}
  midi,settings=bridge(score,0,0,config);self.assertEqual(settings['expressions'],[{**E,'noteId':7}]);notes=convert(midi,settings)['voice_parts'][0]['notes'];self.assertEqual(notes[0]['pitch']['data'],[{'x':0.,'y':-5.,'shape':'l'},{'x':250.,'y':12.,'shape':'l'},{'x':500.,'y':2.,'shape':'l'}]);self.assertFalse(notes[0]['pitch']['snap_first']);self.assertEqual([notes[0]['vibrato'][k] for k in ('length','period','depth')],[70,180,35]);self.assertEqual(notes[1]['vibrato']['length'],0);self.assertTrue(notes[1]['pitch']['snap_first'])
  settings['expressions'][0]['curve']=[{'at':0,'cents':-50},{'at':500,'cents':201},{'at':1000,'cents':20}]
  with self.assertRaises(ValueError):convert(midi,settings)
 def test_expression_only_invalidates_changed_phrase(self):
  f=vocal595_reference.Vocal595('test_three_misses_one_host_then_cache');f.setUp()
  try:
   f.render('first600');rows=json.loads(f.request.read_text());rows[1]['score']['notes'][0]['expression600']=E;f.request.write_text(json.dumps(rows));f.render('changed600');self.assertEqual(f.calls(),['--batch595','single']);receipt=json.loads((f.root/'changed600/phrase-1/receipt.json').read_text());self.assertEqual(receipt['expressions'],[{**E,'noteId':1}]);f.render('cached600');self.assertEqual(len(f.calls()),2)
  finally:f.doCleanups()
 def test_common_contract(self):
  src=lambda f:(R/f).read_text();core=src('Core/avs_core/src/lib.rs');roll=src('Flutter/lib/midi_docks.dart');phrase=src('Flutter/lib/vocal_openutau587.dart');q=src('Flutter/lib/vocal_queue586.dart');runtime=src('Flutter/lib/daw_runtime.dart')
  for v in ['SetMidiExpression600','migrate_expression600','valid_expression600','expression_key600','rows.remove(&key)','asset_meta(&mut a).remove(daw_freeze::KEY)']:self.assertIn(v,core)
  for v in ['_PitchHit600','expressionCurve600','set_midi_expression600','選択音符のビブラート','Platform.isMacOS']:self.assertIn(v,roll)
  self.assertIn('expression600:n.expression600',phrase);self.assertIn('if(n.expression600!=null)n.expression600',phrase);self.assertIn('vocalModelData600(t.asset)',q);self.assertIn('vocalModelKey600(a)==vocalModelKey600(asset)',runtime)
if __name__=='__main__':unittest.main()
