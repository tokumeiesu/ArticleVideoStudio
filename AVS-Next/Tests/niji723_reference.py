"""Independent affine/curve fusion oracle and source wiring, not Dart/GPU execution."""
import math, random, unittest
from pathlib import Path
from niji666_reference import mul, inv, apply
from niji668_reference import reference, transport, shader, f
from niji688_reference import fp_transport
ROOT=Path(__file__).resolve().parents[1]
I=[1.,0.,0.,1.,0.,0.]

class Tests(unittest.TestCase):
    def test_world_chain(self):
        r=random.Random(723); n=0
        def matrix(rigid=False):
            a=r.uniform(-2,2);c,s=math.cos(a),math.sin(a)
            x,y=(1.,1.) if rigid else (r.uniform(.6,1.4),r.uniform(.6,1.4))
            return [c*x,s*x,-s*y,c*y,r.uniform(-3,3),r.uniform(-3,3)]
        for _ in range(800):
            stages=[(bool(r.randrange(2)),matrix(),matrix(True)) for _ in range(r.randrange(2,8))]
            stages.sort(key=lambda v:v[0]) # stable pre before post
            leaf=matrix(); composite=leaf
            for _,g,local in stages:composite=mul(mul(g,mul(local,inv(g))),composite)
            for _ in range(8):
                p=(r.uniform(-10,10),r.uniform(-10,10));expected=apply(leaf,p)
                for _,g,local in stages:expected=apply(g,apply(local,apply(inv(g),expected)))
                self.assertLess(math.dist(expected,apply(composite,p)),2e-10);n+=1
        print('rigid world-chain samples:',n)
    def test_curve_with_rigid_suffix(self):
        r=random.Random(724);n=0;worst=0.
        for _ in range(800):
            count=r.randrange(2,9);spline=bool(r.randrange(2));curve=[(i/(count-1),r.uniform(-.15,.15)) for i in range(count)]
            def affine():
                angle=r.uniform(-1.5,1.5);c,s=math.cos(angle),math.sin(angle)
                return [c,s,-s,c,r.uniform(-.1,.1),r.uniform(-.1,.1)]
            base=affine();suffix=[affine() for _ in range(r.randrange(1,7))];fused=base
            for stage in suffix:fused=mul(stage,fused)
            # Same normalized controls/frames and packed alpha as mode 4.
            encoded=[tuple(map(f,p)) for p in curve];rows=list(map(f,fused))
            for _ in range(8):
                t,a,b=r.random(),r.uniform(-.15,.15),r.uniform(-.15,.15)
                p,d=reference(curve,t,spline);q,e=shader(encoded,f(t),spline)
                if min(math.hypot(*d),math.hypot(*e))<.05:continue
                expected=apply(base,transport(p,d,a,b))
                for stage in suffix:expected=apply(stage,expected)
                actual=apply(rows,fp_transport(q,e,f(a),f(2*f((b+1)*.5)-1)))
                error=math.dist(expected,actual);worst=max(worst,error);self.assertLess(error,5e-6);n+=1
        print('fused curve samples:',n,'max normalized difference:',worst);self.assertGreater(n,6300)
    def test_source_connections(self):
        lib=ROOT/'Flutter/lib'
        for file,tokens in {
            'puppet_path614.dart':['inputWorld723??child.matrix','composeWorld723','final PuppetCurveTransport668? fused723'],
            'puppet_path_nested671.dart':['delta=pathPhysics690(path,delta)','inputWorld723:const <double>[1,0,0,1,0,0]','filters.lastIndexWhere','composeSuffix723(leaf.matrix,0)','composeSuffix723(source.matrix,lastNonRigid723+1)','fused723:fused','affine723?.addAll(pendingAffine723)'],
            'puppet_pose606.dart':['affine723:pathAffine666','pathSource666:pathAffine666.isEmpty?null:posed'],
            'puppet_mesh653.dart':['if(c.fused723!=null)...curveKey(c.fused723!)','pathAffineChecked666','pathCurveChecked668'],
            'puppet_affine659.dart':['pathCurveChecked668(alternative723,finalXY','if(fused!=null)return fused;','(value-expected[k]).abs()>5e-6']}.items():
            text=(lib/file).read_text()
            for token in tokens:self.assertIn(token,text)
        nested=(lib/'puppet_path_nested671.dart').read_text()
        self.assertLess(nested.index('delta=pathPhysics690(path,delta)'),nested.index('inputWorld723:const'))
        self.assertLess(nested.index('visit(outer,const <PuppetPart>[])'),nested.index('affine723?.addAll'))

if __name__=='__main__':unittest.main(verbosity=2)
