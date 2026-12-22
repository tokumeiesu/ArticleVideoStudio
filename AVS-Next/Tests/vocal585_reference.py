"""Source wiring and independent math references, not Flutter/Rust execution."""
from pathlib import Path
import unittest,random,bisect,math,struct
R=Path(__file__).resolve().parents[1]
def src(p):return (R/p).read_text()
class Vocal585(unittest.TestCase):
 def test_lyrics(self):
  s=src('Flutter/lib/midi_docks.dart'); self.assertIn('if(lyricId!=null)Positioned.fill(child:TextFieldTapRegion',s);self.assertIn('onTap:()=>FocusManager.instance.primaryFocus?.unfocus()',s);self.assertLess(s.index('if(lyricId!=null)Positioned.fill'),s.index('for(final n in visible.where((n)=>n[\'id\']==lyricId))'));self.assertIn('onSubmitted:(_)=>finish()',s)
 def test_soundfont(self):
  s=src('Core/avs_core/src/midi.rs');self.assertIn('SF_RECEIPTS585',s);self.assertIn('if hit{return Ok(())}',s);self.assertIn('load_soundfont(settings.soundfont.as_ref()',s);self.assertIn('sf_stamp585(path)?',s);d=src('Flutter/lib/daw_instruments.dart');self.assertIn('await Isolate.run',d);self.assertIn('await runAudioJob',d);self.assertIn("extensions:['sf2']",d)
 def test_singing(self):
  d=src('Flutter/lib/midi_docks.dart');m=src('Flutter/lib/daw_runtime.dart');c=src('Core/avs_core/src/lib.rs');self.assertNotIn('OpenUtau 公式導入ガイド',d);self.assertNotIn('()=>renderDawVocal',d)
  for t in ["voice:'OpenUtau'","voice:'VOICEVOX'","voice:'AivisSpeech'",'VocalQueue586','configureVocalInstrument585','set_midi_voice585']:self.assertIn(t,d)
  for t in ['setupOpenUtau(context,teto:true)','setupMobileTetoBank(context,forHost:true)','parseSpeechVoices(provider','AivisScoreClient()','JapaneseVCVPhonemizer','set_midi_plugin_render','_padVocalWorker585','source_sha256','splitVocalScore586(singingScore']:self.assertIn(t,m)
  self.assertIn('Command::SetMidiVoice585',c);self.assertIn('daw_chord_follow::set(&mut p,&id,false)',c);self.assertIn('set_midi_voice585',src('Flutter/lib/main.dart'))
 def test_thumbnail_time(self):
  self.assertIn('MidiClipPainter585',src('Flutter/lib/main.dart'));s=src('Flutter/lib/midi_clip585.dart');self.assertIn('midiClipNotes585(score,duration,offset)',s);self.assertIn('points[mid].tick<=tick',s)
  rng=random.Random(585)
  for _ in range(3000):
   ppq=rng.choice((96,480,960));ts=[0]+sorted(rng.sample(range(1,5000),4));us=[rng.randrange(200000,900000) for _ in ts];prefix=[0.]
   for i in range(1,len(ts)):prefix.append(prefix[-1]+(ts[i]-ts[i-1])*us[i-1]/1e6/ppq)
   def calc(t):
    i=bisect.bisect_right(ts,t)-1;return prefix[i]+(t-ts[i])*us[i]/1e6/ppq
   def linear(t):return sum(max(0,min(t,ts[i+1] if i+1<len(ts) else t)-x)*us[i]/1e6/ppq for i,x in enumerate(ts))
   a=rng.randrange(6000);b=a+rng.randrange(1,900);self.assertAlmostEqual(calc(a),linear(a));self.assertAlmostEqual(calc(b),linear(b));offset=rng.random()*5;dur=rng.random()*8+.1;x,y=max(0,calc(a)-offset),min(dur,calc(b)-offset)
   if y>x:self.assertTrue(0<=x<y<=dur)
 def test_drum(self):
  s=src('Flutter/lib/daw_instruments.dart');self.assertIn("$p (${drumNote(p)})",s);self.assertIn('n~/12-1',s);self.assertIn('入力 $active (${drumNote(active)})',s)
if __name__=='__main__':unittest.main(verbosity=2)
