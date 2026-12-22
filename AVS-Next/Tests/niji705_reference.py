"""Actual Swift math/raster checks and isolated iOS build staging (not iOS runtime)."""
import importlib.util, hashlib, math, os, pathlib, plistlib, random, re, shutil, subprocess, tempfile, unittest, zipfile
from types import SimpleNamespace
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
IOS=ROOT/'Adapters/iOS';CLASSES=IOS/'Niji705/ios/Classes';ASSET=ROOT/'Flutter/assets/environment/niji_tracker697_source.zip'
spec=importlib.util.spec_from_file_location('niji_ios705',IOS/'niji_ios705.py');mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
class Test705(unittest.TestCase):
    def test_stage_attach_and_reject(self):
        with tempfile.TemporaryDirectory() as d:
            root=pathlib.Path(d);app=root/'app';work=root/'work';work.mkdir();(app/'ios/Runner').mkdir(parents=True)
            (app/'pubspec.yaml').write_text('dependencies:\n  avs_native:\n    path: ../avs_native\n');plist=app/'ios/Runner/Info.plist';plist.write_bytes(plistlib.dumps({'CFBundleExecutable':'Runner'}))
            ctx=SimpleNamespace(source=ROOT,work=work,app=app)
            with patch.dict('os.environ',{'AVS_NEXT_NIJI_IOS705':'0'}):
                self.assertFalse(mod.prepare(ctx));self.assertEqual(mod.flags(ctx),[]);self.assertNotIn('NSCameraUsageDescription',plistlib.loads(plist.read_bytes()))
            with patch.dict('os.environ',{},clear=False):
                os.environ.pop('AVS_NEXT_NIJI_IOS705',None);self.assertTrue(mod.prepare(ctx))
            with patch.dict('os.environ',{'AVS_NEXT_NIJI_IOS705':'1'}):self.assertTrue(mod.enabled())
            with patch.dict('os.environ',{'AVS_NEXT_NIJI_IOS705':'invalid'}):
                with self.assertRaises(ValueError):mod.enabled()
            self.assertEqual(mod.flags(ctx),['--dart-define=AVS_NIJI_IOS705=true']);self.assertIn('path: ../avs_niji_ios705',(app/'pubspec.yaml').read_text());self.assertIn('NSCameraUsageDescription',plistlib.loads(plist.read_bytes()))
            lock=app/'ios/Podfile.lock';lock.write_text('PODS:\n  - avs_niji_ios705 (0.1.0):\n    - Flutter\n  - MediaPipeTasksVision (0.10.21):\n    - MediaPipeTasksCommon\n  - MediaPipeTasksCommon (0.10.21)\n')
            bundle=root/'Runner.app';bundle.mkdir();shutil.copy2(plist,bundle/'Info.plist');mod.attach(ctx,bundle);mod.verify(ctx,bundle)
            (bundle/mod.MODEL).write_bytes(b'bad')
            with self.assertRaises(RuntimeError):mod.verify(ctx,bundle)
            lock.write_text(lock.read_text().replace('0.10.21','0.10.22'))
            with self.assertRaises(RuntimeError):mod.attach(ctx,bundle)
            self.assertEqual(hashlib.sha256((work/mod.PLUGIN/mod.MODEL).read_bytes()).hexdigest(),mod.SHA)
    def test_transport_and_edges(self):
        with zipfile.ZipFile(ASSET) as z:up=z.read('native/tracker/upstream/face_connections.hpp').decode()
        expected=[int(v) for pair in re.findall(r'\{(\d+), (\d+)\}',up) for v in pair]
        self.assertEqual(expected,list(map(int,re.findall(r'\d+',(CLASSES/'AvsNijiMath705.swift').read_text().split('static let edges:[Int] = [',1)[1]))))
        s=(CLASSES/'AvsNijiTracker705.swift').read_text();dart=(ROOT/'Flutter/lib/niji_embedded696.dart').read_text();adapter=(IOS/'build_adapter.py').read_text()
        for key in ['avs.niji.mobile703','AVCaptureDevice.requestAccess','alwaysDiscardsLateVideoFrames','self.generation==token','self.latest=nil','AVCaptureSession.wasInterruptedNotification','UIApplication.didEnterBackgroundNotification','CVPixelBufferLockBaseAddress','detect(videoFrame:image','FlutterStandardTypedData','AvsNijiMath705.compose(video,wire,mode)']:self.assertIn(key,s)
        for key in ['AVS_NIJI_IOS705','Abi.iosArm64','NijiMobile703.poll']:self.assertIn(key,dart)
        for key in ["load_bundle('niji_ios705').prepare(ctx)","load_bundle('niji_ios705').attach(ctx,bundle)","load_bundle('niji_ios705').verify(ctx,bundle)"]:self.assertIn(key,adapter)
    @unittest.skipUnless(shutil.which('swiftc') and shutil.which('g++'),'Swift and C++ compilers needed')
    def test_compiled_math(self):
        with tempfile.TemporaryDirectory() as d:
            p=pathlib.Path(d)
            with zipfile.ZipFile(ASSET) as z:
                for name in z.namelist():
                    if name.startswith('native/tracker/include/') or name.endswith('/tracking.hpp'):z.extract(name,p)
            cpp=(ROOT/'Tests/niji703_reference.py').read_text().split("(p/'runner.cpp').write_text(r'''",1)[1].split("''')",1)[0]
            (p/'runner.cpp').write_text(cpp)
            (p/'main.swift').write_text('''import Foundation
let n=Int(readLine()!)!;for _ in 0..<n {let values=readLine()!.split(separator:" ").map{Double(Float($0)!)};let pts=(0..<478).map{SIMD3<Double>(values[$0*3],values[$0*3+1],values[$0*3+2])};let r=AvsNijiMath705.pose(pts);print(AvsNijiMath705.keys.map{String(r[$0]!)}.joined(separator:" "))}
precondition(AvsNijiMath705.pose(Array(repeating:.zero,count:478)).isEmpty)
let raw:[UInt8]=[12,34,56,255,78,90,12,255];let mask:[UInt8]=[0,2]
precondition(AvsNijiMath705.compose(raw,mask,0)==[0,0,0,255,0,0,0,255]);precondition(AvsNijiMath705.compose(raw,mask,1)==raw);precondition(AvsNijiMath705.compose(raw,mask,2)==[0,0,0,255,255,0,0,255]);precondition(AvsNijiMath705.compose(raw,mask,3)==[12,34,56,255,255,0,0,255]);precondition(AvsNijiMath705.compose(raw,mask,4).isEmpty)
let wire=AvsNijiMath705.wire(3,3,[SIMD3<Double>(0.5,0.5,0)]);precondition(wire==[0,0,0,0,2,0,0,0,0])
''')
            subprocess.run(['g++','-std=c++17','-O2','-I',str(p/'native/tracker/include'),'-I',str(p/'native/tracker/upstream'),str(p/'runner.cpp'),'-o',str(p/'cpp')],check=True,capture_output=True)
            subprocess.run(['swiftc','-O',str(CLASSES/'AvsNijiMath705.swift'),str(p/'main.swift'),'-o',str(p/'swift')],check=True,capture_output=True)
            rng=random.Random(705);n=128;data=str(n)+'\n'+'\n'.join(' '.join(str(rng.uniform(-1,1)) for _ in range(478*3)) for _ in range(n))+'\n'
            a=subprocess.check_output([str(p/'cpp')],input=data,text=True).splitlines();b=subprocess.check_output([str(p/'swift')],input=data,text=True).splitlines();self.assertEqual(len(a),n);self.assertEqual(len(b),n)
            error=0
            for x,y in zip(a,b):
                ax=list(map(float,x.split()));by=list(map(float,y.split()));self.assertEqual(len(ax),10);self.assertEqual(len(by),10)
                for u,v in zip(ax,by):self.assertTrue(math.isfinite(v));error=max(error,abs(u-v));self.assertAlmostEqual(u,v,places=5)
            print(f'Actual Swift vs upstream C++: {n*10} values, max difference {error:.3g}; preview masks and degenerate input tested')
if __name__=='__main__':unittest.main(verbosity=2)
