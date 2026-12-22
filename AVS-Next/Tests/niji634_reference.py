"""Independent cell-boundary/ear triangulation reference, not Dart execution."""
from pathlib import Path
import unittest,random
ROOT=Path(__file__).resolve().parents[1]
def cross(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def mesh(n,used):
    cells={(x,y) for x in range(n) for y in range(n) if used[y*n+x]}
    def fallback():return [( (x,y),(x,y+1),(x+1,y)) for x,y in cells]+[((x+1,y),(x,y+1),(x+1,y+1)) for x,y in cells],True
    edges=set()
    for x,y in cells:
        p=[(x,y),(x,y+1),(x+1,y+1),(x+1,y)]
        for a,b in zip(p,p[1:]+p[:1]):
            if (b,a) in edges:edges.remove((b,a))
            else:edges.add((a,b))
    links=dict(edges)
    if len(links)!=len(edges) or len(set(links.values()))!=len(edges):return fallback()
    tris=[]
    while links:
        start=next(iter(links));p=[start];v=links.pop(start)
        while v!=start:p.append(v);v=links.pop(v)
        p=[b for a,b,c in zip(p[-1:]+p[:-1],p,p[1:]+p[:1]) if cross(a,b,c)]
        area=sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(p,p[1:]+p[:1]))
        if area>=0 or len(p)>256:return fallback()
        while len(p)>3:
            for i,b in enumerate(p):
                a,c=p[i-1],p[(i+1)%len(p)]
                if cross(a,b,c)<0 and not any(q not in (a,b,c) and max(cross(a,b,q),cross(b,c,q),cross(c,a,q))<=0 for q in p):
                    tris.append((a,b,c));p.pop(i);break
            else:return fallback()
        tris.append(tuple(p))
    return tris,False
class Test(unittest.TestCase):
    def verify(self,n,used):
        t,f=mesh(n,used);self.assertTrue(all(cross(*a)<0 for a in t));self.assertEqual(sum(-cross(*a) for a in t),2*sum(used))
        for y in range(n):
            for x in range(n):
                p=(x+.371,y+.618);inside=any(max(cross(a,b,p),cross(b,c,p),cross(c,a,p))<=0 for a,b,c in t);self.assertEqual(inside,used[y*n+x])
        return len(t),f
    def test_rectangle_and_concave(self):
        self.assertEqual(self.verify(16,[True]*256),(2,False))
        self.assertEqual(self.verify(8,[x<3 or y<3 for y in range(8) for x in range(8)]),(4,False))
    def test_islands_holes_touching(self):
        self.assertEqual(self.verify(8,[(x<2 and y<2) or (x>5 and y>5) for y in range(8) for x in range(8)]),(4,False))
        self.assertTrue(self.verify(8,[not(2<=x<6 and 2<=y<6) for y in range(8) for x in range(8)])[1]);self.assertTrue(self.verify(2,[True,False,False,True])[1])
    def test_random(self):
        r=random.Random(634)
        for _ in range(120):self.verify(8,[r.random()<.65 for i in range(64)])
    def test_source_connection(self):
        s=(ROOT/'Flutter/lib/puppet_contour634.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for v in ['PuppetGrid611.allowed','PuppetCompact619.geometry','area>=0','totalArea!=2*used.where','rgba[(py*w+px)*4+3]!=0']:self.assertIn(v,s)
        for v in ['AutoMesh / Contour (basic)','contour:true','Isolate.run(()=>PuppetContour634.geometry','PuppetContour634.create(doc,part,contourResult)']:self.assertIn(v,d)
if __name__=='__main__':unittest.main(verbosity=2)
