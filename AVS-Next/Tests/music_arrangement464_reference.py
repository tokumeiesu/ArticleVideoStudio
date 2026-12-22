"""Host reference and source wiring checks; not execution of Dart/Rust."""
import io,json,random,struct,unittest
from pathlib import Path
from music_generation463_reference import parse
R=Path(__file__).resolve().parents[1]
def check(parts,bars,limit=16):
    if len(parts) not in (2,3): raise ValueError('parts')
    for i,p in enumerate(parts):
        parse(json.dumps({'notes':p}),bars,limit)
        lo,hi=[(24,96),(24,60),(35,81)][i]
        if any(not lo<=r[2]<=hi for r in p): raise ValueError('pitch')
def vlq(n):
    out=[n&127];n>>=7
    while n:out.insert(0,128|(n&127));n>>=7
    return bytes(out)
def reference(parts,bars,bpm,program):
    check(parts,bars);end=bars*1920
    tracks=[[(0,1,b'\xff\x51\x03'+round(60e6/bpm).to_bytes(3,'big')),(0,1,b'\xff\x58\x04\x04\x02\x18\x08')]]
    for i,rows in enumerate(parts):
        ch=[0,1,9][i];events=[]
        if i<2:events.append((0,1,bytes([0xc0|ch,program if i==0 else 32])))
        for s,l,p,v in rows:
            events.extend([(s*120,2,bytes([0x90|ch,p,v])),((s+l)*120,0,bytes([0x80|ch,p,0]))])
        tracks.append(events)
    out=b'MThd'+struct.pack('>IHHH',6,1,len(tracks),480)
    for events in tracks:
        body=b'';last=0
        for at,_,b in sorted(events):body+=vlq(at-last)+b;last=at
        body+=vlq(end-last)+b'\xff\x2f\x00';out+=b'MTrk'+struct.pack('>I',len(body))+body
    return out
class Test(unittest.TestCase):
    def test_grid(self):
        rng=random.Random(464)
        for i in range(1000):
            bars=rng.choice([1,2,4]);s=rng.randrange(bars*16);l=rng.randrange(1,bars*16-s+1)
            p=[[s,l,48,90]];parts=[p,p,[[s,l,36,100]]][:2+i%2];check(parts,bars)
            with self.assertRaises(ValueError):check([p,p+p],bars)
            with self.assertRaises(ValueError):check([p,[[s,l,61,90]]],bars)
        for bad in [[],[[[0,1,60,90]]],[[[0,1,60,90]],[]],[[[0,1,60,90]],[[0,1,48,90]],[[0,1,82,90]]]]:
            with self.assertRaises(ValueError):check(bad,1)
    def test_smf_interop_reference(self):
        try:import mido
        except ImportError:self.skipTest('optional host mido not installed')
        parts=[[[0,4,60,90],[4,4,60,90]],[[0,8,48,80]],[[0,1,36,100]]]
        for bpm in [40,100,120,240]:
            for n in [2,3]:
                score=mido.MidiFile(file=io.BytesIO(reference(parts[:n],2,bpm,24)))
                self.assertEqual((score.type,score.ticks_per_beat,len(score.tracks)),(1,480,n+1))
                self.assertAlmostEqual(score.length,480/bpm,delta=.0000081)
                self.assertEqual([sum(msg.time for msg in t) for t in score.tracks],[3840]*(n+1))
                for i,t in enumerate(score.tracks[1:]):
                    self.assertTrue(all(msg.channel==[0,1,9][i] for msg in t if not msg.is_meta))
                    self.assertEqual([msg.program for msg in t if msg.type=='program_change'],[[24],[32],[]][i])
    def test_wiring(self):
        for path,need in {
            'Flutter/lib/music_generation463.dart':['parseArrangement464','List<MusicPart464>.unmodifiable','parseMusic463(jsonEncode'],
            'Flutter/lib/music_generation_dock463.dart':['a.generateArrangement464','part:part','music.noteCount'],
            'Flutter/lib/ai_production.dart':['parseArrangement464(completionText(raw)','maxPerPart=bundledLlamaAvailable?8:16','parts464:parts'],
            'Flutter/lib/main.dart':["'parts464':[for(final p in music.parts464)p.notes]"],
            'Core/avs_core/src/midi.rs':['pub fn generated464','s.format=1','[0,1,9][i]','s.tracks.push(events)','format1_channels_and_roundtrip'],
            'Core/avs_core/src/lib.rs':['parts464:Option<Vec<Vec<[u64;4]>>>','ambiguous generated MIDI parts','midi::Score::generated464','register_multitrack_and_reject_ambiguous_payload'],
        }.items():
            text=(R/path).read_text()
            for token in need:self.assertIn(token,text)
if __name__=='__main__':unittest.main()
