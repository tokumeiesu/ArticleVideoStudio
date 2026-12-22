"""Reference geometry and source wiring, not a Flutter execution test."""
import math,random,unittest,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
    def test_rotation_side_and_length(self):
        rng=random.Random(728);count=0
        for _ in range(1000):
            n=rng.randint(2,8);p=[complex(rng.uniform(-20,20),rng.uniform(-20,20)) for _ in range(n)];pivot,drag=rng.sample(range(n),2);a=rng.uniform(-math.pi,math.pi);c=p[pivot]
            # Component matrix, compared to independent complex rotation.
            q=[]
            for i,v in enumerate(p):
                if (drag>pivot and i>pivot) or (drag<pivot and i<pivot):
                    x,y=(v-c).real,(v-c).imag;w=c+complex(math.cos(a)*x-math.sin(a)*y,math.sin(a)*x+math.cos(a)*y);self.assertAlmostEqual(abs(w-(c+(v-c)*complex(math.cos(a),math.sin(a)))),0,places=10);q.append(w)
                else:q.append(v)
            self.assertEqual(q[pivot],c)
            for i in range(1,n):self.assertAlmostEqual(abs(q[i]-q[i-1]),abs(p[i]-p[i-1]),places=10);count+=1
        print('rotation segments',count)
    def test_reference_insertion_and_projection(self):
        rng=random.Random(72801)
        for _ in range(1000):
            p=complex(rng.random(),rng.random());v=complex(rng.uniform(.1,10),rng.uniform(.1,10));q=p+v*rng.random()+v*1j*rng.uniform(-5,5)
            t=max(0,min(1,((q-p).real*v.real+(q-p).imag*v.imag)/abs(v)**2));ref=p+v*t
            self.assertAlmostEqual(((q-ref)/v).real,0,places=10)
    def test_upstream_and_wiring(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            upstream=z.read('nijigenerate-main/source/nijigenerate/viewport/common/mesheditor/tools/pathdeform.d').decode()
        for token in ('ImGuiKey.Tab','io.KeyCtrl','io.KeyShift','lockedPoint + step','findClosestPointOffset','igIsMouseDoubleClicked'):self.assertIn(token,upstream)
        lib=ROOT/'Flutter/lib';d=(lib/'puppet_docks.dart').read_text();e=(lib/'puppet_path_edit728.dart').read_text()
        for token in ('LogicalKeyboardKey.tab','HardwareKeyboard.instance.isControlPressed','HardwareKeyboard.instance.isShiftPressed','Define paths (Tab)','Transform path (Tab)','onDoubleTap:defining&&active','PuppetPathEdit728.transform','onPanCancel:()=>setState(reset)'):self.assertIn(token,d)
        for token in ('doc.canChangePathCurve616(index)','directDynamicScope689(doc,index)','ids.contains(b[\'node\'])','points.length>8','key.resolvedOffsets685(doc,index)','return key.write(doc,index,values)','drag>pivot&&i>pivot','PuppetPath614.closest'):self.assertIn(token,e)
if __name__=='__main__':unittest.main(verbosity=2)
