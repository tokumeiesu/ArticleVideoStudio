"""Independent placement choice and request contract tests, not Dart or Rust execution."""
import unittest, random, copy, json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def resolve(names,choice):
    if choice is None:return names[0] if len(names)==1 and names[0] else None
    if choice=='':return None
    if choice not in names:raise ValueError(choice)
    return choice
class Tests(unittest.TestCase):
    def test_choice(self):
        self.assertEqual(resolve(['A'],None),'A');self.assertIsNone(resolve(['A'],''));self.assertIsNone(resolve(['A','B'],None));self.assertIsNone(resolve([],None));self.assertEqual(resolve(['自動','Rest / 既定姿勢'],'自動'),'自動')
        with self.assertRaises(ValueError):resolve(['A'],'B')
    def test_independent_sessions(self):
        rng=random.Random(648);cache={};serial=0;last={}
        for _ in range(2000):
            id=rng.randrange(12);choice=rng.choice([None,'','A','B']);old=cache.get(id)
            if old is None or old[0]!=choice:serial+=1;cache[id]=(choice,serial)
            if id in last:self.assertEqual(cache[id][1]==last[id][1],choice==last[id][0])
            last[id]=cache[id]
        self.assertEqual(len(cache),12)
    def test_metadata_roundtrip(self):
        original={'id':'1','legacy':{'vendor':123},'asset':'a'};other={'id':'2','asset':'a'};copy1=copy.deepcopy(original)
        copy1['legacy']['puppet_animation648']='';result=json.loads(json.dumps([copy1,other]));self.assertEqual(result[0]['legacy']['puppet_animation648'],'');self.assertEqual(result[0]['legacy']['vendor'],123);self.assertEqual(result[1],other);del copy1['legacy']['puppet_animation648'];self.assertEqual(copy1,original)
    def test_wiring(self):
        core=(ROOT/'Core/avs_core/src/lib.rs').read_text();preview=(ROOT/'Core/avs_core/src/preview.rs').read_text();lib=ROOT/'Flutter/lib';gpu=(lib/'gpu_frame.dart').read_text();frame=(lib/'puppet_frame647.dart').read_text();props=(lib/'property_docks.dart').read_text();view=(lib/'puppet_timeline_view642.dart').read_text()
        for s in ['SetPuppetAnimation648','self.selection==vec![id.clone()]','puppet::validate_animation648','meta.remove(puppet::ANIMATION648)']:self.assertIn(s,core)
        self.assertIn('puppet::animation648(n)',preview);self.assertIn("'puppet_animation648':layer['puppet_animation648']",gpu);self.assertIn("layer.remove('puppet_animation648')",frame);self.assertIn('saved.$1==choice',frame);self.assertIn('set_puppet_animation648',props);self.assertIn('PuppetAnimationChoice648.choice(widget.clip)',view)
if __name__=='__main__':unittest.main(verbosity=2)
