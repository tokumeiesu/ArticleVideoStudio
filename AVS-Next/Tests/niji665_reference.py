"""Nested Grid composed-cage GPU leaf reference. No Dart or GPU execution."""
import math,random,unittest
from pathlib import Path
from niji660_reference import old
from niji661_reference import f, coefficients, dot, gpu
from niji663_reference import wide_block, shader
ROOT=Path(__file__).resolve().parents[1]

def points(ax,ay):return [(x,y) for y in ay for x in ax]
def flat(p):return [v for xy in p for v in xy]
def add(a,b):return [(x+u,y+v) for (x,y),(u,v) in zip(a,b)]
def diff(a,b):return [(x-u,y-v) for (x,y),(u,v) in zip(a,b)]
I=[1,0,0,1,0,0]
class Test(unittest.TestCase):
    def test_composed_leaf_reference(self):
        rng=random.Random(665);accepted=0
        for i in range(1200):
            def axis(n):return [-10]+sorted(rng.sample(range(-8,9,2),n-2))+[10]
            def matrix():
                t=rng.uniform(-.5,.5);x=rng.uniform(.8,1.2);y=rng.uniform(.8,1.2)
                return [math.cos(t)*x,math.sin(t)*x,-math.sin(t)*y,math.cos(t)*y,rng.uniform(-1,1),rng.uniform(-1,1)]
            cages=[]
            for j in range(rng.randrange(2,9)):
                ax,ay=axis(rng.randrange(2,9)),axis(rng.randrange(2,9));rest=points(ax,ay)
                own=[(rng.uniform(-.3,.3),rng.uniform(-.3,.3)) for _ in rest]
                cages.append((ax,ay,rest,own,matrix(),bool(rng.randrange(2))))
            combined=cages[0][3]
            for parent,child in zip(cages,cages[1:]):
                ax,ay,_,_,g,dyn=parent;_,_,rest,own,m,_=child
                sample=add(rest,own) if dyn else rest
                inherited=diff(old(ax,ay,g,m,sample,rest,flat(combined)),rest)
                combined=add(own,inherited)
            ax,ay,_,_,g,dyn=cages[-1];m=matrix();nx,ny=len(ax),len(ay)
            xy=[(rng.uniform(-8,8),rng.uniform(-8,8)) for _ in range(8)]
            # GPU eligibility requires equal base/sample for static leaf, or
            # dynamic leaf uses already deformed source vertices for both.
            if dyn:xy=add(xy,[(.1,-.2)]*len(xy))
            expected=old(ax,ay,g,m,xy,xy,flat(combined));scale=4;ox,oy=xy[0]
            a=coefficients(g,m,(ox,oy),[ax[0],ax[-1]],[ay[0],ay[-1]],[0]*8,scale)
            b=wide_block(ax,ay,flat(combined),g,scale)
            a[3]=3;a[8:10]=[nx,ny]
            r=list(map(f,[m[0]*scale/384,m[2]*scale/384,(m[0]*ox+m[2]*oy+m[4])*scale/384,-m[1]*scale/216,-m[3]*scale/216,-(m[1]*ox+m[3]*oy+m[5])*scale/216]))
            for (x,y),(ex,ey) in zip(xy,expected):
                x,y=f(x-ox),f(y-oy)
                if any(sum(abs(a[k+j])*abs(z) for j,z in enumerate([x,y,1]))>2 for k in [0,4]):continue
                p,u,v=shader(a,b,r,x,y,nx,ny)
                if any(min(abs(t-.0001),abs(t-.9999))<3e-5 for t in [u,v]):continue
                q=((m[0]*ex+m[2]*ey+m[4])*scale/384,-(m[1]*ex+m[3]*ey+m[5])*scale/216)
                self.assertLess(max(abs(p[k]-q[k]) for k in (0,1)),1e-5);accepted+=1
        self.assertGreater(accepted,8000)
    def test_ancestor_not_applied_twice(self):
        a=[0,1];rest=points(a,a);outer=[(.25,0)]*4;inner=[(.125,0)]*4
        composed=add(inner,diff(old(a,a,I,I,rest,rest,flat(outer)),rest))
        self.assertEqual(composed,[(.375,0)]*4)
        self.assertEqual(old(a,a,I,I,[(.25,.5)],[(.25,.5)],flat(composed)),[(.625,.5)])
    def test_static_separate_deform_not_equivalent(self):
        a=[0,1];off=[0,0,1,0,0,0,1,0];rest=[(.2,.5)];posed=[(.4,.5)]
        static=old(a,a,I,I,rest,posed,off);dynamic=old(a,a,I,I,posed,posed,off)
        self.assertAlmostEqual(static[0][0],.6);self.assertAlmostEqual(dynamic[0][0],.8)
        self.assertNotEqual(static,dynamic)
    def test_source_wiring(self):
        p=(ROOT/'Flutter/lib/puppet_pose606.dart').read_text();m=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text()
        for token in ['for(final index in leaves.keys)','final composed=cages[parent]','spec.x.length<=17&&spec.y.length<=17','List<double>.unmodifiable(composed)','directGridOffsets661.addAll(leafCages665)','gridSource661:directGridOffsets661.isEmpty?null:posed']:self.assertIn(token,p)
        self.assertLess(p.index('nestedPose631(doc,posed,root,offsets)'),p.index('directGridOffsets661.addAll(leafCages665)'))
        for token in ['directGridOffsets661[parent]!','sample[i]==base[i]','gridLattice662','return PuppetAffineGeometry659.build(xy','directGridOffsets661:pose.directGridOffsets661']:self.assertIn(token,m)
if __name__=='__main__':unittest.main(verbosity=2)
