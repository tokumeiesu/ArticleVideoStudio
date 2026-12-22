"""Independent PMD9 float32 transport reference, not a GPU or Dart run."""
import math, random, struct, unittest, zipfile
from pathlib import Path
from niji660_reference import old, inverse
ROOT=Path(__file__).resolve().parents[1]
def f(x):return struct.unpack('<f',struct.pack('<f',x))[0]
def cell(a,t):
    t=max(0,min(1,t));i=0
    while i<len(a)-2 and t>=a[i+1]:i+=1
    u=f(f(t-a[i])/f(a[i+1]-a[i]));return i,0 if u<=.0001 else 1 if u>=.9999 else u
def mix(a,b,t):return f(f(a*f(1-t))+f(b*t))
def blend(ax,ay,off,x,y):
    i,u=cell(ax,x);j,v=cell(ay,y);k=j*len(ax)+i;n=len(ax)
    return tuple(mix(mix(off[k][d],off[k+1][d],u),mix(off[k+n][d],off[k+n+1][d],u),v) for d in (0,1))
def axis(a):return [f((x-a[0])/(a[-1]-a[0])) for x in a]
def clip(m,p):return (f((m[0]*p[0]+m[2]*p[1])/96),f(-(m[1]*p[0]+m[3]*p[1])/54))
def flat(p):return [v for xy in p for v in xy]
class Test(unittest.TestCase):
    def test_nested_parent_interpolation(self):
        r=random.Random(674);count=0;err=0
        for _ in range(1500):
            def axes():return [-10]+sorted(r.sample(range(-8,9,2),r.randrange(3)))+[10]
            def matrix():
                t=r.uniform(-.6,.6);a,b=r.uniform(.6,1.5),r.uniform(.6,1.5);return [a*math.cos(t),a*math.sin(t),-b*math.sin(t),b*math.cos(t),r.uniform(-3,3),r.uniform(-3,3)]
            ax,ay,bx,by=axes(),axes(),axes(),axes();g,m=matrix(),matrix();rest=[(x,y) for y in by for x in bx];parent=[(r.uniform(-2,2),r.uniform(-2,2)) for _ in range(len(ax)*len(ay))];child=[(r.uniform(-2,2),r.uniform(-2,2)) for _ in rest];dynamic=bool(r.randrange(2));sample=[(x+u,y+v) if dynamic else (x,y) for (x,y),(u,v) in zip(rest,child)]
            inherited=old(ax,ay,g,m,sample,rest,flat(parent));composed=[(u+x-a,v+y-b) for (u,v),(x,y),(a,b) in zip(child,inherited,rest)]
            pa=[clip(g,p) for p in parent];ch=[clip(m,p) for p in child];gpu=[]
            for (x,y),own in zip(sample,ch):
                sx,sy=inverse(g,m[0]*x+m[2]*y+m[4],m[1]*x+m[3]*y+m[5]);sx=f(max(0,min(1,(sx-ax[0])/(ax[-1]-ax[0]))));sy=f(max(0,min(1,(sy-ay[0])/(ay[-1]-ay[0]))));d=blend(axis(ax),axis(ay),pa,sx,sy);gpu.append(tuple(f(a+b) for a,b in zip(own,d)))
            ref=[clip(m,p) for p in composed]
            # Mirror the production precision admission: reject ambiguous snaps.
            if max(abs(a-b) for p,q in zip(gpu,ref) for a,b in zip(p,q))>1e-6:continue
            for _ in range(6):
                x,y=f(r.random()),f(r.random());p=blend(axis(bx),axis(by),gpu,x,y);q=blend(axis(bx),axis(by),ref,x,y);e=max(abs(a-b) for a,b in zip(p,q));err=max(e,err);self.assertLess(e,1.1e-6);count+=1
        self.assertGreater(count,8500);print('PMD9 admitted leaf samples:',count,'max clip delta:',err)
    def test_constant_offsets_not_doubled(self):
        a=[0.,1.];p=[(.25,-.125)]*4;c=[(.125,.25)]*4;g=[tuple(f(a+b) for a,b in zip(v,blend(a,a,p,.3,.6))) for v in c];self.assertEqual(blend(a,a,g,.5,.5),(.375,.125))
    def test_wiring(self):
        checks={'Flutter/lib/puppet_pose606.dart':['nestedOwn674:Map.unmodifiable','nestedOwn674[cage.index]'], 'Flutter/lib/puppet_mesh653.dart':['PuppetNestedGpu674.build','root631(pre,outer)==outer','if(nested!=null)return nested'], 'Flutter/lib/puppet_nested_gpu674.dart':['gridLattice662','block[80+i]','geo.lattice662!','outer.raw[\'dynamic\']'], 'Flutter/lib/puppet_affine659.dart':['nested674?0x39444d50','hasNested'], 'Core/avs_core/src/puppet_mesh653.rs':['b"PMD9"','validate_lattice662(&parent','invalid PMD9 nested samples'], 'Core/avs_core/src/gpu_puppet653.wgsl':['nested_control674','grid_u.w==5.0','nested_point674(20u,i)'], 'Flutter/lib/puppet_docks.dart':['focusMatrix674(box.size','selectPart(target.index)'], 'Flutter/lib/puppet_viewport670.dart':['focusMatrix674','part.center-frame.center']}
        for name,tokens in checks.items():
            s=(ROOT/name).read_text()
            for t in tokens:self.assertIn(t,s,name)
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            s=z.read('nijigenerate-main/source/nijigenerate/project.d').decode();self.assertIn('largestViewport/largestBounds',s);self.assertIn('clamp(factor*0.90, 0.1, 2.5)',s)
            s=z.read('nijigenerate-main/source/nijigenerate/panels/inspector/part.d').decode();self.assertIn('incFocusCamera(welded.target)',s)
if __name__=='__main__':unittest.main(verbosity=2)
