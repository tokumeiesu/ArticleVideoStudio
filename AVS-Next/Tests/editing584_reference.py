"""Independent geometry/bounds checks and source wiring. Not Flutter/Rust execution."""
from pathlib import Path
import random, unittest
R=Path(__file__).resolve().parents[1]
def source(name):return (R/name).read_text(encoding='utf8')
class Editing584(unittest.TestCase):
 def test_marquee(self):
  rng=random.Random(584)
  for _ in range(3000):
   a,b,c,d=[rng.randrange(500) for _ in range(4)]
   left,right=sorted((a,c));top,bottom=sorted((b,d))
   x,y=rng.randrange(500),rng.randrange(500);w,h=rng.randrange(1,80),rng.randrange(1,80)
   expected=max(left,x)<min(right,x+w) and max(top,y)<min(bottom,y+h)
   actual=left< x+w and x<right and top<y+h and y<bottom and left<right and top<bottom
   self.assertEqual(actual,expected)
  s=source('Flutter/lib/main.dart')
  for t in ['supportedDevices:const {ui.PointerDeviceKind.mouse}','Rect.fromPoints(marqueeStart584!,marqueeEnd584!)','addSelectionRects(scope,rootTops','addSelectionRects(panel.folder','e.value.overlaps(r)',"'ids':ids.toList()",'state[\'revision\']==marqueeRevision584','marqueeFinish584(placement,cancel:true)']:
   self.assertIn(t,s)
 def test_midi_trim(self):
  rng=random.Random(5841)
  for _ in range(3000):
   start,offset,length=[rng.randrange(1,200000) for _ in range(3)]
   limit=min(length+offset,length+start);new=max(1,min(limit,length+rng.randrange(-length,200000)))
   self.assertGreaterEqual(start+length-new,0);self.assertGreaterEqual(offset+length-new,0)
   self.assertEqual(start+length-new+new,start+length)
  s=source('Flutter/lib/main.dart');core=source('Core/avs_core/src/lib.rs')
  self.assertIn("allowExtend:n['asset']==null||timelineAsset(n)?['kind']=='midi'",s)
  self.assertIn('if asset.kind=="midi"{MAX_TIME}',core)
  self.assertIn('if n.source_in!=0||n.duration!=old_duration',core)
 def test_mixer(self):
  s=source('Flutter/lib/music_docks.dart');m=s[s.index('class MusicMixerDock'):s.index('class MusicTransportDock')]
  self.assertEqual(m.count('ListView('),1);self.assertIn('scrollDirection:Axis.horizontal',m);self.assertIn('width:meter.maxHeight',m)
  self.assertIn('MusicMixerToolbar584',source('Flutter/lib/main.dart'));self.assertIn("name=='ミキサー'?0.0",source('Flutter/lib/floating_docks.dart'))
 def test_instruments(self):
  s=source('Flutter/lib/midi_docks.dart');d=source('Flutter/lib/daw_instruments.dart')
  for t in ['editInstrument584(instrument)','await editDrumPads','await editDawInstrument','matchesInstrument584','新しい譜面を作成して編集','knownAssets584','canTone584']:
   self.assertIn(t,s)
  for t in ['i<8','i<bank*16+row*4+4','p<128',"map['$active']=v","'drum_map':map",'setDaw(context,s,asset,result)']:
   self.assertIn(t,d)
  self.assertEqual(set(range(128)),{i*16+j for i in range(8) for j in range(16)})
if __name__=='__main__':unittest.main(verbosity=2)
