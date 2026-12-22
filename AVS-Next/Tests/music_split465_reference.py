"""Independent host SMF split reference, not execution of Rust/Flutter."""
import io,unittest
from pathlib import Path
from music_arrangement464_reference import reference
import mido
R=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
 def test_reference_split(self):
  parts=[[[0,4,60,90],[8,1,72,80]],[[4,4,48,70]],[[0,1,36,100],[4,1,38,90]]]
  for bars in (1,2,4):
   for bpm in (40,100,120,240):
    for count in (2,3):
     full=mido.MidiFile(file=io.BytesIO(reference(parts[:count],bars,bpm,24)))
     for i,track in enumerate(full.tracks[1:]):
      score=mido.MidiFile(type=0,ticks_per_beat=480)
      score.tracks.append(mido.merge_tracks([full.tracks[0],track]))
      out=io.BytesIO();score.save(file=out);out.seek(0);parsed=mido.MidiFile(file=out)
      self.assertEqual((parsed.type,len(parsed.tracks),parsed.ticks_per_beat),(0,1,480))
      self.assertAlmostEqual(parsed.length,full.length,places=8)
      self.assertEqual(sum(m.time for m in parsed.tracks[0]),bars*1920)
      self.assertTrue(all(m.channel==[0,1,9][i] for m in parsed.tracks[0] if not m.is_meta))
      self.assertEqual([m.program for m in parsed.tracks[0] if m.type=='program_change'],[[24],[32],[]][i])
      def notes(t):
       at=0;out=[]
       for m in t:
        at+=m.time
        if m.type in ('note_on','note_off'):out.append((at,m.type,m.channel,m.note,m.velocity))
       return out
      self.assertEqual(notes(parsed.tracks[0]),notes(track))
 def test_wiring(self):
  for file,tokens in {
   'Core/avs_core/src/midi.rs':['pub fn generated_parts465','Self::generated464(bpm,bars,program,parts)?','n.track=0','combined.ends[track]','split_retains_tempo_program_channel_and_phrase_end'],
   'Core/avs_core/src/lib.rs':['split465:bool','notes.is_empty()&&parent.is_none()','p.lanes.insert(index+i','generated MIDI would overlap a clip','arrangement output already exists','score.write_new(output)','for file in written','duplicate_selection=Some(ids)','split_register_place_reject_undo_redo','split_pool_only_preserves_lane_count'],
   'Flutter/lib/main.dart':["if(split465)'split465':true",'(!data.split465||scope==null)','split465:data.split465'],
   'Flutter/lib/music_generation_dock463.dart':['パート別に分割して登録','split465:split465&&music.parts464.isNotEmpty'],
   'Flutter/lib/dock_transfer.dart':['this.split465=false'],
  }.items():
   source=(R/file).read_text()
   for token in tokens:self.assertIn(token,source)
if __name__=='__main__':unittest.main()
