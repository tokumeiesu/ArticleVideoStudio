"""Independent geometric reference tests; does not execute Dart."""
import unittest, math, random
from collections import Counter
from pathlib import Path
from niji634_reference import mesh,cross
ROOT=Path(__file__).resolve().parents[1]
def edges(t):return [tuple(sorted((t[i],t[(i+1)%3]))) for i in range(3)]
def refine(tris,w,h,div,budget=10000):
    if len(tris)>budget:raise ValueError('budget')
    points={p for t in tris for p in t}
    dx=(max(x for x,y in points)-min(x for x,y in points))*w;dy=(max(y for x,y in points)-min(y for x,y in points))*h
    a,b=max(dx,dy),min(dx,dy);spacing=max(1,min(a/div,max(b/2,a/(2*div))) if b/a<.2 else a/div)
    def length(e):return math.hypot((e[0][0]-e[1][0])*w,(e[0][1]-e[1][1])*h)
    for _ in range(16):
        marks={max(edges(t),key=length) for t in tris};marks={e for e in marks if length(e)>spacing}
        if not marks or len(tris)+sum(e in marks for t in tris for e in edges(t))>budget:break
        mids={e:tuple((a+b)/2 for a,b in zip(*e)) for e in marks};out=[]
        for t in tris:
            pieces=[t]
            for e in edges(t):
                if e not in mids:continue
                new=[]
                for p in pieces:
                    for i in range(3):
                        a,b,c=p[i],p[(i+1)%3],p[(i+2)%3]
                        if tuple(sorted((a,b)))==e:new.extend([(a,mids[e],c),(mids[e],b,c)]);break
                    else:new.append(p)
                pieces=new
            out.extend(pieces)
        tris=out
    return tris
class Test(unittest.TestCase):
    def verify(self,base,w,h,div,budget=10000):
        t=refine(base,w,h,div,budget)
        self.assertLessEqual(len(t),budget);self.assertTrue(all(cross(*v)<0 for v in t));self.assertAlmostEqual(sum(cross(*v) for v in t),sum(cross(*v) for v in base),places=10)
        # All one-sided refined edges must lie on an original boundary.
        old=Counter(e for f in base for e in edges(f));boundary=[e for e,c in old.items() if c==1]
        def on(p,e):return abs(cross(*e,p))<1e-12 and all(min(a,b)-1e-12<=c<=max(a,b)+1e-12 for a,b,c in zip(*e,p))
        for e,c in Counter(e for f in t for e in edges(f)).items():
            self.assertIn(c,(1,2))
            if c==1:self.assertTrue(any(on(e[0],b) and on(e[1],b) for b in boundary),(e,boundary))
        return t
    def test_rectangle_and_slender(self):
        base=[((0,0),(0,1),(1,0)),((1,0),(0,1),(1,1))]
        t=self.verify(base,256,256,12);self.assertGreater(len(t),2);self.assertTrue(any(0<x<1 and 0<y<1 for f in t for x,y in f))
        self.verify(base,1024,50,12)
    def test_hole_and_islands(self):
        for mask in [[not(2<=x<6 and 2<=y<6) for y in range(8) for x in range(8)],[(x<2 and y<2) or (x>5 and y>5) for y in range(8) for x in range(8)]]:
            t,_=mesh(8,mask);self.verify([tuple((x/8,y/8) for x,y in f) for f in t],256,128,12)
    def test_random_and_budget(self):
        r=random.Random(635)
        for _ in range(60):
            t,_=mesh(8,[r.random()<.65 for i in range(64)]);base=[tuple((x/8,y/8) for x,y in f) for f in t];self.verify(base,r.randrange(60,300),r.randrange(60,300),6,256)
        base=[((0,0),(0,1),(1,0)),((1,0),(0,1),(1,1))];self.assertEqual(len(self.verify(base,256,256,24,3)),2)
    def test_connection(self):
        s=(ROOT/'Flutter/lib/puppet_optimum635.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for v in ['PuppetContour634.geometry(64,used)','minor/major<0.2','tris.length+extra>budget','mids[e]','length2(longest)>threshold']:self.assertIn(v,s)
        for v in ['AutoMesh / Optimum (basic)','optimum:true','Isolate.run(()=>PuppetOptimum635.generate','budget:triangleBudget','10000-doc.parts']:self.assertIn(v,d)
if __name__=='__main__':unittest.main(verbosity=2)
