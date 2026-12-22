"""Independent reference and source wiring checks; not Dart execution."""
import copy, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def move(keys, selection, delta, length):
    if not selection or not selection <= keys.keys(): raise ValueError('selection')
    targets={(u,a,f+delta) for u,a,f in selection}
    if any(f<0 or f>=length for u,a,f in targets) or targets & (keys.keys()-selection):raise ValueError('range/collision')
    return {((u,a,f+delta) if (u,a,f) in selection else (u,a,f)):copy.deepcopy(v) for (u,a,f),v in keys.items()}
class Tests(unittest.TestCase):
    def test_random_group_shift(self):
        rng=random.Random(646)
        for _ in range(2000):
            n=rng.randint(4,100);keys={(u,a,f):{'value':rng.random(),'unknown':(u,a,f)} for u in range(2) for a in range(2) for f in rng.sample(range(n),rng.randint(1,min(n,12)))}
            before=copy.deepcopy(keys);sel=set(rng.sample(list(keys),rng.randint(1,len(keys))));d=rng.randrange(-n,n+1)
            valid=all(0<=f+d<n and ((u,a,f+d) not in keys or (u,a,f+d) in sel) for u,a,f in sel)
            if valid:
                result=move(keys,sel,d,n);self.assertEqual(len(result),len(keys))
                for u,a,f in keys:self.assertEqual(result[u,a,f+d if (u,a,f) in sel else f],keys[u,a,f])
            else:
                with self.assertRaises(ValueError):move(keys,sel,d,n)
            self.assertEqual(keys,before)
    def test_overlap_selected_and_collision(self):
        k={(3,0,1):{'v':1},(3,0,3):{'v':3},(3,1,1):{'v':4},(3,1,5):{'v':5}}
        s={(3,0,1),(3,0,3),(3,1,1)};r=move(k,s,2,10);self.assertEqual(r[3,0,3]['v'],1);self.assertEqual(r[3,0,5]['v'],3)
        with self.assertRaises(ValueError):move(k,s,4,10)
        with self.assertRaises(ValueError):move(k,s,-2,10)
    def test_range_and_delete(self):
        k={(u,a,f):f for u in range(2) for a in range(2) for f in [0,2,4,6]};s={p for p in k if 2<=p[2]<=4 and p[1]==0};self.assertEqual(len(s),4);r={p:v for p,v in k.items() if p not in s};self.assertEqual(len(r),12);self.assertEqual({p for p in k if p not in r},s)
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';batch=(lib/'puppet_anim_batch646.dart').read_text();view=(lib/'puppet_anim_view643.dart').read_text();track=(lib/'puppet_anim_tracks644.dart').read_text()
        for t in ['existing.containsAll(selection)','existing.contains(target)&&!selection.contains(target)','doc.editRoot','keys.removeWhere(chosen)','PuppetAnimEdit643.read(next,name)']:self.assertIn(t,batch)
        for t in ['Multi-select','Select Frame Range','Delete Selected','Move first to Frame','PuppetAnimBatch646.shifted','batch646.contains(key)?batch646:{key}','keepBatch:true']:self.assertIn(t,view)
        for t in ['marked:marked','marks.putIfAbsent','marked.contains(f)']:self.assertIn(t,track)
if __name__=='__main__':unittest.main(verbosity=2)
