"""Run supplied upstream C++ interpolation against separable coefficient reference.
Dart execution is covered by Flutter/test/niji685_test.dart, not this test.
"""
import io, random, subprocess, tarfile, tempfile, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def coefficients(t):
    t2=t*t;t3=t2*t
    return [(-t+2*t2-t3)*.5,(2-5*t2+3*t3)*.5,(t+4*t2-3*t3)*.5,(-t2+t3)*.5]

class Test(unittest.TestCase):
    def test_cpp_cubic(self):
        archive=Path('/mnt/data/nijiexpose-main.zip')
        if not archive.exists(): self.skipTest('supplied upstream ZIP required')
        with zipfile.ZipFile(archive) as z, tarfile.open(fileobj=io.BytesIO(z.read('nijiexpose-main/vendor/nicxlive.tar.gz')),mode='r:gz') as t:
            src=t.extractfile(next(m for m in t.getmembers() if m.name.endswith('/core/param/binding_impl.hpp'))).read().decode()
        cubic=src.split('template <typename T>\ninline T cubicValue(',2)[-1].split('\n}\n',1)[0]
        body='template <typename T>\ninline T cubicValue('+cubic+'\n}\n'
        self.assertIn('p1 * 2.0f',body)
        code='#include <iostream>\n#include <iomanip>\n'+body+'''int main(){float x,y,a[16];while(std::cin>>x>>y){for(auto&v:a)std::cin>>v;float r[4];for(int i=0;i<4;i++)r[i]=cubicValue(a[4*i],a[4*i+1],a[4*i+2],a[4*i+3],x);std::cout<<std::setprecision(9)<<cubicValue(r[0],r[1],r[2],r[3],y)<<"\\n";}}'''
        rng=random.Random(685);lines=[];expected=[]
        for _ in range(1024):
            x,y=rng.random(),rng.random();v=[rng.uniform(-20,20) for _ in range(16)];lines.append(' '.join(map(str,[x,y,*v])))
            wx,wy=coefficients(x),coefficients(y);expected.append(sum(v[j*4+i]*wx[i]*wy[j] for j in range(4) for i in range(4)))
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp);(p/'test.cpp').write_text(code);subprocess.run(['g++','-std=c++17','-O2',str(p/'test.cpp'),'-o',str(p/'test')],check=True)
            got=list(map(float,subprocess.check_output([str(p/'test')],input='\n'.join(lines)+'\n',text=True).splitlines()))
        self.assertEqual(len(got),1024);err=max(abs(a-b) for a,b in zip(got,expected));self.assertLess(err,0.00004);print('Upstream C++ bicubic:',len(got),'max error:',err)
    def test_coefficients(self):
        for i in range(1001):
            t=i/1000;w=coefficients(t);self.assertAlmostEqual(sum(w),1);self.assertAlmostEqual(sum(v*k for v,k in zip([0,1,2,3],w)),1+t)
        self.assertEqual(coefficients(0),[0,1,0,0]);self.assertEqual(coefficients(1),[0,0,1,0])
    def test_shared_wiring(self):
        lib=ROOT/'Flutter/lib';s=(lib/'puppet_key_sample685.dart').read_text();p=(lib/'puppet_pose606.dart').read_text();d=(lib/'puppet_docks.dart').read_text();r=(lib/'niji_live_rig641.dart').read_text();k=(lib/'puppet_keys609.dart').read_text()
        for token in ['PuppetSparse684.resolve(xs,ys,basis)','if(!flag)continue','_plans.length>=8','mode==\'step\'','mode==\'nearest\'','final dense=authored.length==flags.length']:
            self.assertIn(token,s)
        self.assertIn('PuppetKeySample685.read',p);self.assertIn('PuppetKeySample685.read',r)
        for token in ['Interpolation / Cubic','Interpolation / Step','resolvedOffsets685','PuppetPathEdit728.transform']:self.assertIn(token,d)
        self.assertIn('return PuppetKeySample685.read',k);self.assertIn('key.resolvedOffsets685(doc,index)',(lib/'puppet_path_edit728.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
