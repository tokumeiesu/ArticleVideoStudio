"""Independent selection and indexed-weld oracle, plus source integration gates.
Does not execute Dart, Flutter, Rust or a GPU shader."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def range_projection(rows, anchor, end, baseline):
    if anchor not in rows:return {end}
    a,b=sorted((rows.index(anchor),rows.index(end)))
    return baseline | set(rows[a:b+1])

def record(terms, indexed):
    result=[]
    for term in terms:
        if term[0] not in indexed:continue
        if len(result)<6000:result.append(term)
    return result

class Tests(unittest.TestCase):
    def test_ranges(self):
        rng=random.Random(732)
        for _ in range(4096):
            rows=rng.sample(range(100),rng.randrange(1,100));end=rng.choice(rows)
            anchor=rng.randrange(100);baseline=set(rng.sample(range(100),rng.randrange(8)))
            expected={end} if anchor not in rows else baseline | {n for n in rows if (rows.index(n)-rows.index(anchor))*(rows.index(n)-rows.index(end))<=0}
            self.assertEqual(range_projection(rows,anchor,end,baseline),expected)
    def test_weld_admission(self):
        rng=random.Random(1732)
        rescued=0
        for _ in range(1024):
            n=rng.randrange(3,220);indexed=set(rng.sample(range(n),rng.randrange(1,n+1)))
            terms=[(rng.randrange(n),rng.random(),rng.random(),rng.random()) for i in range(rng.randrange(1,7200))]
            actual=record(terms,indexed);expected=[t for t in terms if t[0] in indexed]
            self.assertEqual(actual,expected[:6000]);self.assertEqual(len(actual)>160,len(expected)>160)
            if 160<len(expected)<=6000:rescued+=1
            if len(expected)<=6000:
                for i in indexed:
                    self.assertEqual([t for t in actual if t[0]==i],[t for t in terms if t[0]==i])
        print('indexed weld cases: 1024; formerly rejected, now admitted:',rescued)
    def test_source_wiring(self):
        lib=ROOT/'Flutter/lib';s=(lib/'puppet_node_selection732.dart').read_text();dock=(lib/'puppet_docks.dart').read_text();weld=(lib/'puppet_welding673.dart').read_text()
        for token in ['identical(_document, doc)','_primary == primary','byUuid','_identity == identity','..._rangeBase, ...rows.sublist','_selected.length > 1','doc.editRoot','PuppetDocument.parse(next.encode())','indices.any','opacity.isFinite']:
            self.assertIn(token,s)
        for token in ["nodeSelection732.sync(doc,part.index,identity:model['id'])",'keys.isControlPressed||keys.isMetaPressed','keys.isShiftPressed','onSecondaryTapDown','PuppetNodeBatch732.apply','multi732?batchInspector732()','!multi732&&!touchMulti732','nodeSelection732.clear()','now.snapshot[\'revision\']!=s.snapshot[\'revision\']','now.puppet?.controls.part!=part.index']:
            self.assertIn(token,dock)
        self.assertIn('posed.parts[part].indices.toSet()',weld)
        self.assertLess(weld.index('contains(term.$1)'),weld.index('if(terms.length<6000)'))
        self.assertIn('ax.setRange(i*2,i*2+2,local(a,x,y))',weld)
        self.assertIn('bx[index]+=goal[k]-baseB[index]',weld)
if __name__=='__main__':unittest.main(verbosity=2)
