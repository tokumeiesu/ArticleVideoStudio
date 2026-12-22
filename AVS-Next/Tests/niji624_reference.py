"""Independent group transaction and source checks, not Dart execution."""
import unittest, copy, random
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def scope(nodes, group):
    out=[]
    for i in range(group+1,len(nodes)):
        if nodes[i][0]<=nodes[group][0]:break
        if nodes[i][1] in ('GridDeformer','PathDeformer'):out.append(i)
    return out
def batch(bindings, targets, key_count, replace=False):
    if not targets or len(set(targets))!=len(targets) or any(t<0 for t in targets):raise ValueError()
    plans={t:{k:(t,k) for k in range(key_count) if replace or k not in bindings.get(t,{})} for t in targets}
    out=copy.deepcopy(bindings)
    for t,p in plans.items():out.setdefault(t,{}).update(p)
    return out,sum(map(len,plans.values()))
class Tests(unittest.TestCase):
    def test_scope(self):
        nodes=[(0,'Node'),(1,'Node'),(2,'GridDeformer'),(3,'Part'),(2,'Node'),(3,'PathDeformer'),(4,'Part'),(1,'GridDeformer'),(2,'Part')]
        self.assertEqual(scope(nodes,1),[2,5]);self.assertEqual(scope(nodes,4),[5]);self.assertEqual(scope(nodes,0),[2,5,7])
    def test_preserve(self):
        old={2:{0:'old'},7:{0:'outside'}};new,n=batch(old,[2,5],9)
        self.assertEqual(n,17);self.assertEqual(new[2][0],'old');self.assertEqual(new[7],old[7]);self.assertNotIn(5,old)
        self.assertEqual(batch(new,[2,5],9)[1],0);self.assertEqual(batch(new,[2,5],9,True)[1],18)
    def test_reject(self):
        old={2:{0:'old'}};before=copy.deepcopy(old)
        for t in ([],[2,2],[2,-1]):
            with self.assertRaises(ValueError):batch(old,t,9)
        self.assertEqual(old,before)
    def test_random_key_policy(self):
        rng=random.Random(624)
        for _ in range(500):
            old={i:{k:'old' for k in range(9) if rng.random()<.4} for i in range(7)};targets=rng.sample(list(old),3)
            out,n=batch(old,targets,9);self.assertEqual(n,sum(9-len(old[t]) for t in targets))
            for i in old:
                for k,v in old[i].items():self.assertEqual(out[i][k],v)
                if i not in targets:self.assertEqual(out[i],old[i])
    def test_wiring(self):
        s=(ROOT/'Flutter/lib/puppet_depth_batch623.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text();p=(ROOT/'Flutter/lib/puppet_document.dart').read_text()
        self.assertEqual(s.count('doc.editRoot('),1)
        for token in ['writeMany','descendants','indices.toSet().length','budget>1000000','for(final plan in plans)','if(written==0)return (doc,0,kept)']:self.assertIn(token,s)
        for token in ['Depth → Group Deform Keys','PuppetDepthBatch623.writeMany','cachedSignature!=signature','selected.contains(i)','supported.contains(i)','save(now,model,folder,result)']:self.assertIn(token,d)
        for token in ["protected.contains(b['node'])","a.raw['type']!='Node'","ids.toSet().length!=ids.length"]:self.assertIn(token,p)
if __name__=='__main__':unittest.main(verbosity=2)
