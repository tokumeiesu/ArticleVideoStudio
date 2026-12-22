"""Independent geometry / source-contract checks, not Dart execution."""
from pathlib import Path
import unittest, random, zipfile
ROOT=Path(__file__).resolve().parents[1]
def compact(cols,rows,used):
    # Independent equivalent rectangle partition and conforming triangulation.
    left={(x,y) for y in range(rows) for x in range(cols) if used[y*cols+x]};rects=[]
    while left:
        x,y=min(left,key=lambda p:(p[1],p[0]));r=x+1;b=y+1
        while r<min(cols,x+4) and (r,y) in left:r+=1
        while b<min(rows,y+4) and all((i,b) in left for i in range(x,r)):b+=1
        left.difference_update((i,j) for i in range(x,r) for j in range(y,b));rects.append((2*x,2*y,2*r,2*b))
    corners={(x,y) for l,t,r,b in rects for x in (l,r) for y in (t,b)};tris=[]
    for l,t,r,b in rects:
        p=(sorted((v for v in corners if v[0]==l and t<=v[1]<b),key=lambda v:v[1])+sorted((v for v in corners if v[1]==b and l<=v[0]<r))+sorted((v for v in corners if v[0]==r and t<v[1]<=b),key=lambda v:-v[1])+sorted((v for v in corners if v[1]==t and l<v[0]<=r),reverse=True))
        if len(p)==4:tris.extend([(p[0],p[1],p[3]),(p[3],p[1],p[2])])
        else:tris.extend((a,c,((l+r)//2,(t+b)//2)) for a,c in zip(p,p[1:]+p[:1]))
    return tris

def cross(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
class Test(unittest.TestCase):
    def verify_geometry(self,w,h,used):
        t=compact(w,h,used);self.assertTrue(all(cross(*x)<0 for x in t));self.assertEqual(sum(-cross(*x) for x in t),8*sum(used))
        verts=set(v for tri in t for v in tri)
        for tri in t:
            for a,b in zip(tri,tri[1:]+tri[:1]):
                self.assertFalse(any(v!=a and v!=b and cross(a,b,v)==0 and min(a[0],b[0])<=v[0]<=max(a[0],b[0]) and min(a[1],b[1])<=v[1]<=max(a[1],b[1]) for v in verts),'T junction')
        # Check an interior sample in each original cell; area and winding
        # checks additionally catch lost or overlapping triangle area.
        for y in range(h):
            for x in range(w):
                p=(2*x+.61,2*y+.73);covered=any(all(cross(a,b,p)<=0 for a,b in zip(tri,tri[1:]+tri[:1])) for tri in t)
                self.assertEqual(covered,used[y*w+x])
        return t
    def test_full(self):
        t=self.verify_geometry(8,8,[True]*64);self.assertEqual(len(t),8);self.assertEqual(len({v for tri in t for v in tri}),9)
    def test_uneven_and_holes(self):
        self.verify_geometry(4,4,[True,True,True,True,True,True,False,False,True,True,False,False,True,True,False,False]);self.verify_geometry(8,8,[not (2<=x<6 and 2<=y<6) for y in range(8) for x in range(8)])
    def test_random(self):
        r=random.Random(619)
        for _ in range(80):self.verify_geometry(8,8,[r.random()<.7 for _ in range(64)])
    def test_wiring(self):
        dart=(ROOT/'Flutter/lib/puppet_docks.dart').read_text();d=(ROOT/'Flutter/lib/puppet_depth619.dart').read_text();c=(ROOT/'Flutter/lib/puppet_compact619.dart').read_text()
        for v in ['Depth mapping','PuppetDepth619.write','AutoMesh / Compact Grid','compact:true','PuppetCompact619.create']:self.assertIn(v,dart)
        for v in ["r['depths']=List<double>.of(values)","r.remove('depths')",'doc.extensions.isNotEmpty','depths length/value mismatch']:self.assertIn(v,d)
        for v in ['PuppetGrid611.allowed','PuppetAutoMesh618.create','indices.length>=used.where','map(vertex)']:self.assertIn(v,c)
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            base='nijigenerate-main/source/nijigenerate/'
            s=z.read(base+'ext/nodes/exdepthmapped.d').decode();self.assertIn('serializer.putKey("depths")',s);self.assertIn('depths length must match vertices length',s)
            for node in ['exgriddeformer.d','expathdeformer.d']:self.assertIn('serializeDepths(serializer)',z.read(base+'ext/nodes/'+node).decode())
            s=z.read(base+'ext/nodes/exdepthops.d').decode();self.assertIn('depth-op-base-depths',s)
            s=z.read(base+'viewport/vertex/automesh/optimum.d').decode();self.assertIn('ContourAutoMeshProcessor',s)
if __name__=='__main__':unittest.main(verbosity=2)
