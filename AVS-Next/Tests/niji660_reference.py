"""Independent CPU Grid sampling reference. Does not execute Dart."""
import bisect, random, unittest, math
from collections import OrderedDict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def interval(a,p):
    p=max(a[0],min(a[-1],p));lo=max(0,min(len(a)-2,bisect.bisect_right(a,p)-1));t=(p-a[lo])/(a[lo+1]-a[lo]);return lo,0. if t<=1e-4 else 1. if t>=1-1e-4 else t
def det(m):
    d=m[0]*m[3]-m[1]*m[2]
    if not math.isfinite(d) or abs(d)<1e-12:raise ValueError('singular')
    return d
def inverse(m,x,y,vector=False):
    d=det(m);a=x-(0 if vector else m[4]);b=y-(0 if vector else m[5]);return (m[3]*a-m[2]*b)/d,(-m[1]*a+m[0]*b)/d
def point(g,m,d,a,b):
    x=m[0]*a+m[2]*b+m[4]-g[4];y=m[1]*a+m[3]*b+m[5]-g[5];return (g[3]*x-g[2]*y)/d,(-g[1]*x+g[0]*y)/d
def cell(x,y,p):
    ix,u=interval(x,p[0]);iy,v=interval(y,p[1]);return (iy*len(x)+ix)*2,u,v
def blend(n,off,c):
    a,u,v=c;b=a+2;c=a+n*2;d=c+2
    return tuple(off[a+k]*(1-u)*(1-v)+off[b+k]*u*(1-v)+off[c+k]*(1-u)*v+off[d+k]*u*v for k in (0,1))
def old(x,y,g,m,xy,current,off):
    result=[]
    for (a,b),(px,py) in zip(xy,current):
        c=cell(x,y,inverse(g,m[0]*a+m[2]*b+m[4],m[1]*a+m[3]*b+m[5]));dx,dy=blend(len(x),off,c)
        lx,ly=inverse(m,g[0]*dx+g[2]*dy,g[1]*dx+g[3]*dy,True);result.append((px+lx,py+ly))
    return result
def new(x,y,g,m,xy,current,off,plan=None):
    gd,md=det(g),det(m);result=[]
    for i,((a,b),(px,py)) in enumerate(zip(xy,current)):
        c=plan[i] if plan is not None else cell(x,y,point(g,m,gd,a,b));dx,dy=blend(len(x),off,c)
        wx=g[0]*dx+g[2]*dy;wy=g[1]*dx+g[3]*dy
        result.append((px+(m[3]*wx-m[2]*wy)/md,py+(-m[1]*wx+m[0]*wy)/md))
    return result
class Test(unittest.TestCase):
    def test_exact_static_and_dynamic(self):
        r=random.Random(660);x=[-6,-2,0,1,9];y=[-10,0,10]
        def matrix():
            a=r.uniform(-math.pi,math.pi);sx=r.choice([-1,1])*r.uniform(.1,4);sy=r.uniform(.1,4)
            return [math.cos(a)*sx,math.sin(a)*sx,-math.sin(a)*sy,math.cos(a)*sy,r.uniform(-20,20),r.uniform(-20,20)]
        for _ in range(2000):
            g,m=matrix(),matrix();xy=[(r.uniform(-20,20),r.uniform(-20,20)) for _ in range(8)];current=[(a+r.random(),b-r.random()) for a,b in xy];plan=[cell(x,y,point(g,m,det(g),a,b)) for a,b in xy]
            for _ in range(2):
                off=[r.uniform(-3,3) for _ in range(len(x)*len(y)*2)]
                self.assertEqual(old(x,y,g,m,xy,current,off),new(x,y,g,m,xy,current,off,plan));self.assertEqual(old(x,y,g,m,current,current,off),new(x,y,g,m,current,current,off))
    def test_boundaries_and_singular(self):
        a=[-10,0,5];self.assertEqual(interval(a,-20),(0,0));self.assertEqual(interval(a,20),(1,1));self.assertEqual(interval(a,0),(1,0));self.assertEqual(interval(a,.0001),(1,0));self.assertEqual(interval(a,-.0001),(0,1));self.assertRaises(ValueError,det,[0,0,0,1,0,0]);self.assertRaises(ValueError,det,[float('nan'),0,0,1,0,0])
    def test_cache_exact_keys_and_bound(self):
        cache=OrderedDict();used=0
        def access(key,n):
            nonlocal used
            if key in cache:cache.move_to_end(key);return True
            while cache and (len(cache)>=16 or used+n>120000):used-=cache.popitem(last=False)[1]
            cache[key]=n;used+=n;return False
        key=((0,1),(0,1),(0,0),(1,0,0,1,0,0),(1,0,0,1,0,0));self.assertFalse(access(key,10000));self.assertTrue(access(key,10000))
        for idx in range(5):
            edit=list(key);edit[idx]=edit[idx]+(3,);self.assertFalse(access(tuple(edit),10000))
        for i in range(30):access((i,),10000);self.assertLessEqual(used,120000);self.assertLessEqual(len(cache),16)
        self.assertFalse(access(key,10000))
    def test_wiring(self):
        s=(ROOT/'Flutter/lib/puppet_grid_deformer612.dart').read_text()
        for t in ('_maxPlans660=16,_maxPoints660=120000','same(points,xy)',"grid.raw['dynamic']==true?null:_plan660",'return warp631(grid,posed,xy,current,offsets);','final gd=_det660(g),md=_det660(m);','_blend660(offsets,cell,u,v)','_points660-=_plans660.removeAt(0).cells.length'):self.assertIn(t,s)
        self.assertIn('nestedPose631(doc,posed,root,offsets)',(ROOT/'Flutter/lib/puppet_pose606.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
