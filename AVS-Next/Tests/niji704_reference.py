"""Execute actual Kotlin preview against bundled C++ rasterizer and connectivity.
No Android or Flutter runtime needed; this does not exercise Camera2 or MediaPipe."""
import pathlib, random, re, shutil, struct, subprocess, tempfile, unittest, zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
ANDROID=ROOT/'Adapters/Android'; ASSET=ROOT/'Flutter/assets/environment/niji_tracker697_source.zip'

class Test704(unittest.TestCase):
    def test_upstream_edges(self):
        with zipfile.ZipFile(ASSET) as z:
            upstream=z.read('native/tracker/upstream/face_connections.hpp').decode()
        expected=[int(v) for pair in re.findall(r'\{(\d+), (\d+)\}',upstream) for v in pair]
        body=(ANDROID/'AvsNijiPreview704.kt').read_text().split('private val edges = intArrayOf(',1)[1].split(')',1)[0]
        self.assertEqual(list(map(int,re.findall(r'\d+',body))),expected)
        self.assertEqual(len(expected),5252)
    @unittest.skipUnless(shutil.which('kotlinc') and shutil.which('java') and shutil.which('g++'),'JVM/C++ compilers required')
    def test_compiled_pixel_parity(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td)
            with zipfile.ZipFile(ASSET) as z:
                (p/'face_connections.hpp').write_bytes(z.read('native/tracker/upstream/face_connections.hpp'))
            shutil.copyfile(ROOT/'Flutter/assets/environment/niji_preview699.hpp',p/'niji_preview699.hpp')
            (p/'ref.cpp').write_text(r'''
#include "niji_preview699.hpp"
#include "face_connections.hpp"
#include <iostream>
#include <array>
int main(){int count;std::cin>>count;while(count--){int w,h,n;std::cin>>w>>h>>n;std::vector<std::array<float,2>> points(n);for(auto &v:points)std::cin>>v[0]>>v[1];avs699::Image wire;wire.width=w;wire.height=h;wire.rgba.resize(w*h*4);for(auto e:niji::face_connections)if(e[0]<points.size()&&e[1]<points.size())wire.line(points[e[0]][0],points[e[0]][1],points[e[1]][0],points[e[1]][1]);for(auto v:points)wire.dot(v[0],v[1]);for(int mode=0;mode<4;++mode){std::vector<uint8_t> out(w*h*4);for(int i=0;i<w*h;i++){bool overlay=(mode&2)&&(wire.rgba[i*4]||wire.rgba[i*4+1]||wire.rgba[i*4+2]);for(int k=0;k<3;k++)out[i*4+k]=overlay?wire.rgba[i*4+k]:(mode&1)?((i*19+k*71)&255):0;out[i*4+3]=255;}std::cout.write(reinterpret_cast<char*>(out.data()),out.size());}}}
''')
            (p/'Runner.kt').write_text(r'''
import java.util.Scanner
fun main(){val s=Scanner(System.`in`);s.useLocale(java.util.Locale.US);repeat(s.nextInt()){
 val w=s.nextInt();val h=s.nextInt();val n=s.nextInt();val points=List(n){doubleArrayOf(s.nextFloat().toDouble(),s.nextFloat().toDouble())};val mask=AvsNijiPreview704.wire(w,h,points)
 val raw=ByteArray(w*h*4){i->if(i%4==3)255.toByte() else ((i/4*19+(i%4)*71) and 255).toByte()};val before=raw.copyOf();val prior=mask.copyOf()
 for(mode in 0..3){val out=AvsNijiPreview704.compose(w,h,raw,mask,mode);System.out.write(out)};check(raw.contentEquals(before)&&mask.contentEquals(prior))
 };System.out.flush()
 check(AvsNijiPreview704.wire(2,2,listOf(doubleArrayOf(Double.NaN,0.5),doubleArrayOf(0.5,Double.POSITIVE_INFINITY))).all{it==0.toByte()})
 check(AvsNijiPreview704.wire(2,2,null).all{it==0.toByte()})
 for(mode in listOf(-1,4))try{AvsNijiPreview704.compose(1,1,ByteArray(4),ByteArray(1),mode);error("invalid accepted")}catch(_:IllegalArgumentException){}
 try{AvsNijiPreview704.compose(321,1,ByteArray(4),ByteArray(1),1);error("invalid size accepted")}catch(_:IllegalArgumentException){}
}
''')
            subprocess.run(['g++','-std=c++17','-O2',str(p/'ref.cpp'),'-o',str(p/'ref')],check=True,capture_output=True)
            subprocess.run(['kotlinc',str(ANDROID/'AvsNijiPreview704.kt'),str(p/'Runner.kt'),'-include-runtime','-d',str(p/'run.jar')],check=True,capture_output=True)
            rng=random.Random(704);cases=[];pixels=0
            for w,h in [(1,1),(2,3),(17,31),(320,240),(240,320//2),(128,96),(37,1),(1,240)]:
                for n in (0,1,100,478):
                    coords=[(rng.uniform(-0.15,1.15),rng.uniform(-0.15,1.15)) for _ in range(n)]
                    if n:coords[0]=(1.,0.)
                    cases.append(f'{w} {h} {n}\n'+' '.join(f'{a:.9g} {b:.9g}' for a,b in coords));pixels+=w*h*4
            data=(str(len(cases))+'\n'+'\n'.join(cases)+'\n').encode()
            a=subprocess.check_output([str(p/'ref')],input=data);b=subprocess.check_output(['java','-jar',str(p/'run.jar')],input=data)
            self.assertEqual(len(a),pixels*4);self.assertEqual(len(b),len(a));self.assertTrue(a==b,'pixel mismatch')
            print(f'{len(cases)*4} compiled Kotlin vs C++ mode/frame cases; {pixels:,} pixels byte-identical; invalid input and immutable layer checks')
    def test_shared_transport(self):
        native=(ANDROID/'AvsNijiTracker703.kt').read_text();dart=(ROOT/'Flutter/lib/niji_embedded696.dart').read_text();bridge=(ROOT/'Flutter/lib/niji_mobile703.dart').read_text()
        for token in ['AtomicReference<Preview704?>','latest?.getAndSet(null)','AvsNijiPreview704.compose(width,height,video,wire,mode)','AvsNijiPreview704.wire(pw,ph,points)','"revision" to revision']:
            self.assertIn(token,native)
        for token in ['previewControls700=true','NijiMobile703.poll(mode:mode,revision:revision)','NijiMobile703.matchesPreview704(packet,_previewMode700,_previewRevision700)','_clearPreview699(); // invalidate']:
            self.assertIn(token,dart)
        self.assertIn("packet['mode']==mode&&packet['revision']==revision",bridge)
        self.assertIn("'AvsNijiPreview704.kt'",(ANDROID/'build_adapter.py').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
