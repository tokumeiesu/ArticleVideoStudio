"""Independent staged affine/branch reference and source wiring (not Dart execution)."""
import random
import math
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

class Tests(unittest.TestCase):
    def test_recursive_filter_order(self):
        rng=random.Random(720)
        comparisons=0
        def apply(m,p):
            a,b,c,d,x,y=m
            return a*p[0]+c*p[1]+x,b*p[0]+d*p[1]+y
        def compose(a,b):
            ax,ay,az,aw,at,au=a;bx,by,bz,bw,bt,bu=b
            return (ax*bx+az*by,ay*bx+aw*by,ax*bz+az*bw,ay*bz+aw*bw,ax*bt+az*bu+at,ay*bt+aw*bu+au)
        for _ in range(1000):
            depth=rng.randint(3,7)
            modes=[bool(rng.getrandbits(1)) for _ in range(depth)]
            modes[0]=False;modes[-1]=True
            stages=[]
            for mode in modes:
                angle=rng.uniform(-2,2);c,s=math.cos(angle),math.sin(angle)
                stages.append((mode,(c,s,-s,c,rng.uniform(-10,10),rng.uniform(-10,10))))
            # stable per-stage traversal (new approach), versus composed matrices.
            order=[i for mode in (False,True) for i in range(depth) if stages[i][0]==mode]
            matrix=(1,0,0,1,0,0)
            for i in order:matrix=compose(stages[i][1],matrix)
            for _ in range(8):
                point=(rng.uniform(-40,40),rng.uniform(-40,40));actual=point
                for mode,m in sorted(stages,key=lambda x:x[0]):actual=apply(m,actual)
                self.assertLess(math.dist(actual,apply(matrix,point)),1e-10)
                comparisons+=1
        print('multi-stage affine reference points:',comparisons)
    def test_recursive_branches_and_budgets(self):
        # Shared parent drivers advance once and are used only along their own branch.
        tree={1:[2],2:[3,5],3:[4],5:[6]};drivers={1,3,5};calls=[];leaves={}
        def walk(i,chain):
            if i not in tree:leaves[i]=chain;return
            if i in drivers:calls.append(i)
            for j in tree[i]:walk(j,chain+[i])
        walk(1,[])
        self.assertEqual(calls,[1,3,5]);self.assertEqual(leaves,{4:[1,2,3],6:[1,2,5]})
        def admit(depth,paths,vertices,drivers,static,dynamic):
            return depth<=8 and 1<paths<=64 and vertices<=2000 and drivers<=32 and static and dynamic
        self.assertTrue(admit(8,64,2000,32,True,True))
        for invalid in [(9,64,2000,32,True,True),(8,65,2000,32,True,True),(8,64,2001,32,True,True),(8,64,2000,33,True,True),(8,64,2000,32,False,True)]:self.assertFalse(admit(*invalid))
    def test_source_connections(self):
        lib=ROOT/'Flutter/lib';nested=(lib/'puppet_path_nested671.dart').read_text();doc=(lib/'puppet_document.dart').read_text();pose=(lib/'puppet_pose606.dart').read_text()
        for token in ['mixedDepth720=8','mixedPathLimit720=64','mixedVertexLimit720=2000','level>mixedDepth720','++count>mixedPathLimit720','vertices<=mixedVertexLimit720','count>1&&hasStatic&&hasDynamic','prepare(child)','final chain=[...ancestors,path]','applyLeaf(child,chain)','for(final dynamicMode in [false,true])','active.containsKey(p.index)','gpu668:i==filters.length-1?','visit(outer,const <PuppetPart>[])']:
            self.assertIn(token,nested)
        self.assertLess(nested.index('prepare(outer);'),nested.index('void applyLeaf'))
        self.assertIn('PuppetPathNested671.mixedScope708(this,index)',doc)
        self.assertIn('PuppetPathNested671.mixedScope708(next,outer.index)',doc)
        self.assertIn('patches.addAll(leaves);pathOffsets671.addAll(cages);pathCurve668.addAll(curves)',pose)
if __name__=='__main__':unittest.main(verbosity=2)
