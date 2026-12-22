"""Independent reference checks for skeleton topology, not Dart execution."""
import unittest
from pathlib import Path
from collections import deque
ROOT=Path(__file__).resolve().parents[1]
D=[(0,-1),(1,-1),(1,0),(1,1),(0,1),(-1,1),(-1,0),(-1,-1)]
def thin(points):
    p=set(points)
    for _ in range(256):
        changed=False
        for phase in (0,1):
            remove=set()
            for x,y in p:
                n=[(x+dx,y+dy) in p for dx,dy in D]
                if not 2<=sum(n)<=6 or sum(not n[i] and n[(i+1)%8] for i in range(8))!=1:continue
                groups=((0,2,4),(2,4,6)) if phase==0 else ((0,2,6),(0,4,6))
                if any(all(n[i] for i in g) for g in groups):continue
                remove.add((x,y))
            changed|=bool(remove);p-=remove
        if not changed:return p
    raise ValueError('convergence')
def path(points,count):
    if not points:raise ValueError('empty')
    visited={next(iter(points))};q=deque(visited)
    while q:
        x,y=q.popleft()
        for dx,dy in D:
            v=(x+dx,y+dy)
            if v in points and v not in visited:visited.add(v);q.append(v)
    if visited!=points:raise ValueError('disconnected')
    p=thin(points);g={}
    for x,y in p:
        n=[(x+dx,y+dy) in p for dx,dy in D]
        g[x,y]=[(x+dx,y+dy) for i,(dx,dy) in enumerate(D) if n[i] and not(i%2 and (n[i-1] or n[(i+1)%8]))]
    ends=sorted((v for v,n in g.items() if len(n)==1),key=lambda v:(v[1],v[0]))
    if len(ends)!=2 or any(len(n) not in (1,2) for n in g.values()):raise ValueError('branch or loop')
    out=[ends[0]];prev=None
    while True:
        ns=[v for v in g[out[-1]] if v!=prev]
        if not ns:break
        if len(ns)!=1 or len(out)>=len(g):raise ValueError('path')
        prev=out[-1];out.append(ns[0])
    if len(out)!=len(g):raise ValueError('disconnected')
    def area(i):
        a,b,c=out[i-1:i+2];return abs((b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]))
    while len(out)>count:out.pop(min(range(1,len(out)-1),key=area))
    return out
class Test(unittest.TestCase):
    def test_strips(self):
        for w in range(1,12):
            for h in (24,45,64):
                p={(x,y) for x in range(w) for y in range(h)};out=path(p,5)
                self.assertTrue(2<=len(out)<=5);self.assertTrue(all(v in p for v in out));self.assertGreater(out[-1][1]-out[0][1],h-w-3)
    def test_bend(self):
        p={(x,y) for x in range(3) for y in range(20)}|{(x,y) for x in range(3,20) for y in range(17,20)}
        out=path(p,5);self.assertTrue(any(x<4 and y>14 for x,y in out));self.assertGreater(out[-1][0],12)
    def test_rejections(self):
        for p in (set(),{(0,0)}, {(0,0),(8,8)}, {(x,5) for x in range(11)}|{(5,y) for y in range(11)}, {(x,y) for x in range(12) for y in range(12) if x in (0,11) or y in (0,11)}):
            with self.assertRaises(ValueError):path(p,5)
    def test_connection(self):
        s=(ROOT/'Flutter/lib/puppet_skeleton636.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text();doc=(ROOT/'Flutter/lib/puppet_document.dart').read_text()
        for v in ('PuppetGrid611.allowed','localPoints636:local','PuppetContour634.create','PuppetOptimum635.generate','threshold=15','path.length!=graph.length'):self.assertIn(v,s)
        for v in ('Isolate.run(()=>PuppetSkeleton636.plan','Skeleton / PathDeformer','元のメッシュを保持','Optimumも生成'):self.assertIn(v,d)
        self.assertIn('m[0]*localPoints636[i]+m[2]*localPoints636[i+1]+m[4]',doc)
if __name__=='__main__':unittest.main(verbosity=2)
