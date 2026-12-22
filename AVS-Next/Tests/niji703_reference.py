"""Android runner/model staging and actual Kotlin landmark math vs bundled C++.
No Android SDK or Flutter execution is implied by these tests."""
import hashlib, importlib.util, math, pathlib, random, shutil, subprocess, tempfile, unittest, zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
ANDROID=ROOT/'Adapters/Android'; ASSET=ROOT/'Flutter/assets/environment/niji_tracker697_source.zip'
SHA='64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff'
spec=importlib.util.spec_from_file_location('android703',ANDROID/'build_adapter.py'); adapter=importlib.util.module_from_spec(spec);spec.loader.exec_module(adapter)
class Test703(unittest.TestCase):
    def test_actual_runner_stage(self):
        for gradle in ('build.gradle.kts','build.gradle'):
            with tempfile.TemporaryDirectory() as tmp:
                app=pathlib.Path(tmp);base=app/'android/app';folder=base/'src/main/kotlin/test';folder.mkdir(parents=True)
                activity=folder/'MainActivity.kt';activity.write_text('package test\n\nclass MainActivity : FlutterActivity()\n')
                (base/gradle).write_text('')
                manifest=base/'src/main/AndroidManifest.xml';manifest.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android"><application/></manifest>')
                assets=app/'assets/environment';assets.mkdir(parents=True);shutil.copyfile(ASSET,assets/ASSET.name)
                adapter.enable_local_speech(app);adapter.install_studio_adjacent(app);adapter.install_niji703(app)
                prior=activity.read_bytes();adapter.install_studio_adjacent(app);adapter.install_niji703(app);self.assertEqual(prior,activity.read_bytes())
                text=activity.read_text();self.assertEqual(text.count('private var niji703:'),1);self.assertIn('niji703?.permissionResult(requestCode, grantResults) != true && capture?.permissionResult',text);self.assertIn('niji703?.stop(); super.onStop()',text)
                self.assertIn('android.permission.CAMERA',manifest.read_text());self.assertEqual((base/gradle).read_text().count('com.google.mediapipe:tasks-vision:0.10.21'),1)
                model=base/'src/main/assets/avs_niji703/face_landmarker.task';self.assertEqual(hashlib.sha256(model.read_bytes()).hexdigest(),SHA)
                fixture=app/'fixture.apk'
                with zipfile.ZipFile(fixture,'w') as z:z.write(model,'assets/avs_niji703/face_landmarker.task');z.writestr('lib/arm64-v8a/libmediapipe_tasks_vision_jni.so',b'fixture')
                with zipfile.ZipFile(fixture) as z:adapter.verify_niji703(z)
        print('Actual runner generation / rerun, both Gradle forms, permission, model staging and fixture APK gate')
    def test_shared_transport(self):
        dart=(ROOT/'Flutter/lib/niji_embedded696.dart').read_text();bridge=(ROOT/'Flutter/lib/niji_mobile703.dart').read_text();native=(ANDROID/'AvsNijiTracker703.kt').read_text()
        for token in ('Abi.androidArm64','NijiMobile703.cameras()','NijiMobile703.start','NijiMobile703.poll','NijiMobile703.stop','epoch!=_mobileEpoch703','_preview699.add(NijiPreviewFrame699'):self.assertIn(token,dart)
        for token in ('avs.niji.mobile703','w>320','h>240','v.isFinite'):self.assertIn(token,bridge)
        for token in ('acquireLatestImage','AtomicReference','getAndSet(null)','if(opening)return','setOutputFaceBlendshapes(true)','detectForVideo','Camera permission denied','MessageDigest','if(!cancelled)latest.set'):self.assertIn(token,native)
        self.assertNotIn('java.net.',native);self.assertNotIn('FileOutputStream',native)
    @unittest.skipUnless(shutil.which('kotlinc') and shutil.which('java') and shutil.which('g++'),'JVM and C++ compilers required')
    def test_pose_math(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=pathlib.Path(tmp)
            with zipfile.ZipFile(ASSET) as z:
                for name in z.namelist():
                    if name.startswith('native/tracker/include/') or name.endswith('/tracking.hpp'):z.extract(name,p)
            (p/'runner.cpp').write_text(r'''
#include "tracking.hpp"
#include <iostream>
#include <iomanip>
int main(){std::cout<<std::setprecision(17);int count;std::cin>>count;for(int i=0;i<count;i++){MpNormalizedLandmark points[478]{};for(auto &v:points)std::cin>>v.x>>v.y>>v.z;MpNormalizedLandmarks l{};l.landmarks=points;l.landmarks_count=478;niji::PoseTracker t;auto p=t.calculate(l);auto q=p.quaternion;double w=q[3],x=-q[2],y=q[0],z=-q[1],k=180/3.14159265358979323846;for(auto v:p.nose)std::cout<<v<<' ';std::cout<<k*atan2(2*(w*x+y*z),1-2*(x*x+y*y))<<' '<<k*asin(std::clamp(2*(w*y-z*x),-1.,1.))<<' '<<k*atan2(2*(w*z+x*y),1-2*(y*y+z*z))<<' ';for(auto v:p.gaze_right)std::cout<<v<<' ';for(auto v:p.gaze_left)std::cout<<v<<' ';std::cout<<'\n';}}
''')
            (p/'Runner.kt').write_text('''import java.util.Scanner
fun main(){val scan=Scanner(System.`in`);scan.useLocale(java.util.Locale.US);repeat(scan.nextInt()){val pts=List(478){DoubleArray(3){scan.nextFloat().toDouble()}};println(AvsNijiPose703.signals(pts).values.joinToString(" "))};check(AvsNijiPose703.rgb(16,128,128)==0xff000000.toInt());check(AvsNijiPose703.rgb(235,128,128)==0xffffffff.toInt());try{AvsNijiPose703.signals(List(478){DoubleArray(3)});error("degenerate accepted")}catch(_:IllegalArgumentException){} }''')
            subprocess.run(['g++','-std=c++17','-O2','-I',str(p/'native/tracker/include'),'-I',str(p/'native/tracker/upstream'),str(p/'runner.cpp'),'-o',str(p/'runner')],check=True,capture_output=True)
            subprocess.run(['kotlinc',str(ANDROID/'AvsNijiPose703.kt'),str(p/'Runner.kt'),'-include-runtime','-d',str(p/'runner.jar')],check=True,capture_output=True)
            rng=random.Random(703);count=128;data=str(count)+'\n'+'\n'.join(' '.join(str(rng.uniform(-1,1)) for _ in range(478*3)) for _ in range(count))+'\n'
            a=subprocess.check_output([str(p/'runner')],input=data,text=True).splitlines();b=subprocess.check_output(['java','-jar',str(p/'runner.jar')],input=data,text=True).splitlines()
            self.assertEqual(len(a),count);self.assertEqual(len(b),count);maxdiff=0
            for x,y in zip(a,b):
                av=list(map(float,x.split()));bv=list(map(float,y.split()));self.assertEqual(len(av),10);self.assertEqual(len(bv),10)
                for v,w in zip(av,bv):self.assertTrue(math.isfinite(w));maxdiff=max(maxdiff,abs(v-w));self.assertAlmostEqual(v,w,places=5)
            print(f'Compiled Kotlin vs original C++: {count} landmark sets, {count*10} values, max difference {maxdiff:.3g}; RGB black/white and degenerate input checks')
if __name__=='__main__':unittest.main(verbosity=2)
