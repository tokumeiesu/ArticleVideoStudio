"""Independent grid and SMF clock reference, plus source integration checks.
The production MIDI writer is Rust; its SDK tests are separate.
"""
import json, random, unittest
from pathlib import Path
R=Path(__file__).resolve().parents[1]

def parse(raw,bars,maximum=32):
    d=json.loads(raw)
    if type(d) is not dict or set(d)!={'notes'} or bars not in (1,2,4): raise ValueError('format')
    rows=d['notes']
    if type(rows) is not list or not 1<=len(rows)<=maximum: raise ValueError('count')
    ends={}
    for row in rows:
        if type(row) is not list or len(row)!=4 or any(type(n) is not int for n in row): raise ValueError('row')
        s,l,p,v=row
        if not (0<=s<bars*16 and 1<=l<=bars*16-s and 24<=p<=96 and 1<=v<=127): raise ValueError('range')
    for s,l,p,v in sorted(rows):
        if ends.get(p,0)>s: raise ValueError('overlap')
        ends[p]=s+l
    return rows

class Test(unittest.TestCase):
    def test_grid(self):
        rng=random.Random(463)
        for _ in range(1000):
            bars=rng.choice([1,2,4]); bpm=rng.randrange(40,241)
            s=rng.randrange(bars*16); l=rng.randrange(1,bars*16-s+1)
            rows=[[s,l,60,80],[s,l,64,90]]
            self.assertEqual(parse(json.dumps({'notes':rows}),bars),rows)
            self.assertLessEqual((s+l)*120,bars*1920)
            self.assertAlmostEqual(bars*1920/480*round(60e6/bpm)/1e6,bars*240/bpm,delta=0.0000081)
            with self.assertRaises(ValueError):parse(json.dumps({'notes':rows+[rows[0]]}),bars)
        for v in [0,128,False,1.0]:
            with self.assertRaises(ValueError):parse(json.dumps({'notes':[[0,1,60,v]]}),1)
    def test_wiring(self):
        for path,need in {
          'Flutter/lib/ai_production.dart':['generateMusic463','await _complete','parseMusic463(completionText(raw)','generatedMusic463=const [];mediaProposal'],
          'Flutter/lib/music_generation_dock463.dart':['GeneratedMusicDrag463','registerGeneratedMusic463','a.generateMusic463','ListenableBuilder'],
          'Flutter/lib/main.dart':["'op':'add_generated_music463'",'data is GeneratedMusicDrag463','ai.generatedMusic463.contains','ai.removeGeneratedMusic463'],
          'Core/avs_core/src/midi.rs':['pub fn generated463','s.ends[0]=limit*120','s.validate()?;Ok(s)'],
          'Core/avs_core/src/lib.rs':['Command::AddGeneratedMusic463','generated MIDI would overlap a clip','p.validate()?;score.write_new(&path)?','generated_music463_tests'],
        }.items():
            text=(R/path).read_text()
            for n in need:self.assertIn(n,text)
if __name__=='__main__':unittest.main()
