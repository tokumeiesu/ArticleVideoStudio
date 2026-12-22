"""Actual filesystem/subprocess fixture for cached desktop worker. No voice synthesis."""
import json,os,runpy,sys,tempfile,unittest,wave
from pathlib import Path
from unittest.mock import patch
R=Path(__file__).resolve().parents[1];DAW=R/'Flutter/assets/daw_runtime'
# Source worker needs this path for the memory admission script.
import shutil
class Vocal589(unittest.TestCase):
 def test_real_batch_cache_and_integrity(self):
  if os.name=='nt':self.skipTest('POSIX executable fixture')
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);worker=root/'worker';shutil.copytree(DAW,worker);shutil.copyfile(R/'Flutter/assets/environment/inference_budget.py',worker/'inference_budget.py')
   bundle=root/'bundle';(bundle/'host').mkdir(parents=True);(bundle/'voicebanks/teto').mkdir(parents=True)
   bank=bundle/'voicebanks/teto/voice.wav';bank.write_bytes(b'fixture singer bytes')
   host=bundle/'host/AvsOpenUtauHost';host.write_text(f'#!{sys.executable}\n'+'''import sys,pathlib,json,wave,struct
root=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[3]);cache=root/'Cache'/'fixture-count';old=int(cache.read_text()) if cache.exists() else 0;cache.write_text(str(old+1))
if sys.argv[2]=='--list':out.write_text(json.dumps({'singers':[{'id':'fixture','name':'teto'}],'phonemizers':['JapaneseVCVPhonemizer']}))
else:
 with wave.open(str(out),'wb') as w:w.setparams((2,2,44100,4410,'NONE',''));w.writeframes(struct.pack('<hh',500,500)*4410)
''');host.chmod(0o755)
   ou=runpy.run_path(str(worker/'MidiR129a/openutau.py'));sha=ou['seal'](bundle)
   # Actual worker imports and executes, but this fixture substitutes the native synthesizer.
   entry=runpy.run_path(str(worker/'openutau_admission.py'))['execute_batch589'];cache=root/'cache';inp=root/'request.json'
   config={'singer':'fixture','phonemizer':'JapaneseVCVPhonemizer','source':'fixture','license':'fixture'}
   score={'ppq':480,'end':480,'tempos':[{'tick':0,'us':500000}],'programs':[0]*16,'notes':[{'id':1,'track':0,'channel':0,'start':0,'length':480,'pitch':60,'velocity':90,'lyric':'あ'}]}
   inp.write_text(json.dumps([{'score':{**score,'notes':[{**score['notes'][0],'pitch':60+i}]},'track':0,'channel':0,'config':config} for i in range(3)]))
   entry(bundle,sha,'openutau-list',bundle,root/'list',cache)
   copy=cache/sha/'data/Singers/teto/voice.wav';before=copy.stat();self.assertEqual(copy.read_bytes(),bank.read_bytes())
   self.assertEqual(entry(bundle,sha,'openutau-batch',inp,root/'out',cache),{'count':3})
   self.assertEqual(copy.stat().st_mtime_ns,before.st_mtime_ns);self.assertEqual(copy.stat().st_ino,before.st_ino)
   self.assertEqual((cache/sha/'data/Cache/fixture-count').read_text(),'4')
   for i in range(3):self.assertEqual(json.loads((root/f'out/phrase-{i}/receipt.json').read_text())['wav']['frames'],4410)
   entry(bundle,sha,'openutau-list',bundle,root/'list-again',cache)
   self.assertEqual(entry(bundle,sha,'openutau-batch',inp,root/'again',cache),{'count':3})
   self.assertEqual((cache/sha/'data/Cache/fixture-count').read_text(),'4')
   # Corruption of one cached WAV regenerates only that phrase.
   next((cache/sha/'avs-phrases589').glob('*.wav')).write_bytes(b'bad')
   entry(bundle,sha,'openutau-batch',inp,root/'repair',cache)
   self.assertEqual((cache/sha/'data/Cache/fixture-count').read_text(),'5')
   cancel=root/'cancel';cancel.touch()
   with self.assertRaises(InterruptedError):entry(bundle,sha,'openutau-batch',inp,root/'cancelled',cache,cancel)
   self.assertFalse((root/'cancelled/phrase-0').exists())
   bank.write_bytes(b'changed singer')
   with self.assertRaisesRegex(ValueError,'contents changed'):entry(bundle,sha,'openutau-batch',inp,root/'bad',cache)
 def test_batch_cache_and_ui_wiring(self):
  read=lambda p:(R/p).read_text()
  v=read('Flutter/lib/vocal_openutau587.dart');self.assertIn('missing[key]=part.score',v);self.assertIn('pinned589[key]=hit',v);self.assertIn('if(missing.isNotEmpty)await prepare589',v)
  d=read('Flutter/lib/daw_runtime.dart');self.assertIn("'openutau-batch'",d);self.assertIn("'--cancel-file'",d);self.assertIn('monitor.cancel()',d)
  m=read('Flutter/lib/midi_docks.dart');self.assertIn('noteMenu589(d.globalPosition',m);self.assertIn('target.notes.where((n)=>!ids.contains',m);self.assertIn('onSecondaryTapUp:widget.enabled?',m)
  p=read('Flutter/lib/raster_preview.dart');self.assertIn('if(widget.rangeMode&&widget.onSelectRange!=null&&!widget.playing)Positioned.fill(child:GestureDetector(behavior:HitTestBehavior.opaque,dragStartBehavior:DragStartBehavior.down,onSecondaryTapUp:',p)
  main=read('Flutter/lib/main.dart');self.assertIn('newLaneBottom589:true',main);self.assertIn('occupiedHeight589+rowHeight',main)
  rust=read('Core/avs_core/src/lib.rs');self.assertIn('if new_lane_bottom{p.lanes.push(entry);}',rust);self.assertIn('new lane conflicts with explicit lane',rust)
if __name__=='__main__':unittest.main(verbosity=2)
