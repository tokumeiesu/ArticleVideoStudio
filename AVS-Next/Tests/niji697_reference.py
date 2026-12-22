"""Offline integration tests. Compiled stand-ins are NOT MediaPipe or SDL."""
import hashlib, importlib.util, json, os, pathlib, shutil, subprocess, sys, tempfile, unittest, zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSETS=ROOT/'Flutter/assets/environment';SCRIPT=ASSETS/'niji_tracker697_install.py';SOURCE=ASSETS/'niji_tracker697_source.zip'
spec=importlib.util.spec_from_file_location('niji697',SCRIPT);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
UPSTREAM=pathlib.Path('/mnt/data/nijiexpose-main.zip')

class Test(unittest.TestCase):
    def test_source(self):
        self.assertEqual(m.sha(SOURCE),m.SOURCE_SHA)
        with zipfile.ZipFile(SOURCE) as z:
            self.assertEqual(hashlib.sha256(z.read('vendor/nijitrack/models/face_landmarker.task')).hexdigest(),m.MODEL_SHA)
            self.assertIn('nijitrack_source_sdk',z.read('native/tracker/NijitrackSource.cmake').decode())
            self.assertIn('URL_HASH',z.read('CMakeLists.txt').decode())
            if UPSTREAM.exists():
                with zipfile.ZipFile(UPSTREAM) as upstream:
                    for name in z.namelist():
                        if name!='CMakeLists.txt':self.assertEqual(z.read(name),upstream.read('nijiexpose-main/'+name),name)
            self.assertIn('vendor/nijitrack/models/LICENSE.apache-2.0',z.namelist())
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);dest=p/'source';m.extract_source(SOURCE,dest);m.extract_source(SOURCE,dest)
            (dest/'LICENSE').write_text('tampered')
            with self.assertRaises(ValueError):m.extract_source(SOURCE,dest)
            bad=p/'bad.zip';bad.write_bytes(b'bad')
            with self.assertRaises(ValueError):m.extract_source(bad,p/'bad-source')
        print('Pinned source subset and cache tamper checks passed')

    @unittest.skipUnless(sys.platform.startswith('linux') and shutil.which('g++'),'Linux C++ fixture required')
    def test_build_publish_probe(self):
        # Exercise the actual Python installer end-to-end with a fake CMake
        # executable pointing to compiled ABI fixtures, no internet or camera.
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);fixture=p/'fixtures';fixture.mkdir()
            with zipfile.ZipFile(SOURCE) as z:(fixture/'embedded.h').write_bytes(z.read('native/tracker/embedded.h'))
            (fixture/'tracker.cpp').write_text(r'''#include "embedded.h"
#include <fstream>
#include <string>
#include <cstdlib>
struct S{int n;};
extern "C" void* nt_start(const NtConfig* c,char*,int) noexcept {
 if(!c||!c->image||!c->model||c->preview||c->key_callback||c->repeat!=1||c->fps!=30)return nullptr;
 std::ifstream f(c->image,std::ios::binary);unsigned char a=0;f.read(reinterpret_cast<char*>(&a),1);if(a!=137)return nullptr;
 return new S{0};
}
extern "C" int nt_poll(void* v,NtFrame* f,char*,int) noexcept {auto s=static_cast<S*>(v);if(s->n++>0)return 0;*f={};if(std::getenv("AVS_NIJI_FIXTURE_FAIL"))f->face_present=1;return 2;}
extern "C" void nt_stop(void* v) noexcept {delete static_cast<S*>(v);}
extern "C" int nt_event(void*,const void*) noexcept{return 0;}
extern "C" int nt_devices(void(*)(int,const char*,void*),void*,char*,int) noexcept {std::abort();}
''')
            (fixture/'sdl.cpp').write_text('extern "C" int fixture_sdl(){return 1;}')
            for src,lib in [('tracker.cpp','tracker.so'),('sdl.cpp','sdl.so')]:subprocess.run(['g++','-std=c++20','-shared','-fPIC',str(fixture/src),'-o',str(fixture/lib)],check=True,capture_output=True)
            cmake=p/'fixture-cmake';cmake.write_text('#!'+sys.executable+'\n'+r'''import pathlib,sys,shutil
args=sys.argv[1:];f=pathlib.Path(__file__).parent/'fixtures'
if '-B' in args:
 b=pathlib.Path(args[args.index('-B')+1]);b.mkdir(parents=True,exist_ok=True)
 sdk=b/'sdk';sdk.mkdir(exist_ok=True);(sdk/'licenses').mkdir(exist_ok=True)
 for n in ('LICENSE.mediapipe','LICENSE.halide','SOURCE.txt'):(sdk/n).write_text('fixture')
 for n in ('tracker.so','sdl.so'):shutil.copyfile(f/n,b/n)
 (b/'LICENSE.SDL').write_text('fixture')
 (b/'avs-artifacts-Release.txt').write_text('\n'.join(str(x) for x in (b/'tracker.so',b/'sdl.so',b/'LICENSE.SDL',sdk))+'\n')
''');cmake.chmod(0o755)
            # Test tool presence independently from actual build. Any missing
            # compiler in this fixture path has an inert placeholder.
            tools=p/'tools';tools.mkdir();oldpath=os.environ['PATH'];oldfail=os.environ.get('AVS_NIJI_FIXTURE_FAIL')
            for name in ('ninja','clang','clang++','git','jq','curl','tar','pkg-config','javac','bash'):
                if not shutil.which(name):(tools/name).write_text('#!/bin/sh\nexit 0\n');(tools/name).chmod(0o755)
            os.environ['PATH']=str(tools)+os.pathsep+oldpath
            def invoke(data,fail=False,cancel=False):
                stop=p/'cancel'
                if stop.exists():stop.unlink()
                if cancel:stop.touch()
                env=os.environ.copy()
                if fail:env['AVS_NIJI_FIXTURE_FAIL']='1'
                else:env.pop('AVS_NIJI_FIXTURE_FAIL',None)
                return subprocess.run([sys.executable,'-I','-S','-B',str(SCRIPT),'--platform','linux','--data-root',str(data),'--source',str(SOURCE),'--cmake',str(cmake),'--cancel',str(stop)],env=env,capture_output=True,text=True,timeout=30)
            try:
                data=p/'data';r=invoke(data);self.assertEqual(r.returncode,0,r.stdout+r.stderr)
                dest=data/'NijiTracker/linux';m.validate_record(dest,'linux');self.assertIn('synthetic-image-inference-no-camera',(dest/'stage.json').read_text())
                original=(dest/'stage.json').read_bytes();r=invoke(data);self.assertEqual(r.returncode,0,r.stdout+r.stderr);self.assertEqual((dest/'stage.json').read_bytes(),original)
                (dest/'libSDL3.so.0').write_bytes(b'broken');r=invoke(data);self.assertNotEqual(r.returncode,0);self.assertIn('checksum mismatch',r.stderr)
                bad=p/'bad';r=invoke(bad,fail=True);self.assertNotEqual(r.returncode,0);self.assertFalse((bad/'NijiTracker/linux').exists())
                stopped=p/'stopped';r=invoke(stopped,cancel=True);self.assertNotEqual(r.returncode,0);self.assertFalse((stopped/'NijiTracker/linux').exists())
            finally:
                os.environ['PATH']=oldpath
                if oldfail is not None:os.environ['AVS_NIJI_FIXTURE_FAIL']=oldfail
            print('Compiled ABI fixture: publish/recheck/tamper/failed probe/cancel verified')

    def test_integration(self):
        d=ROOT/'Flutter/lib';a=(d/'environment_niji_tracker697.dart').read_text();b=(d/'environment_setup.dart').read_text();c=(d/'niji_live607.dart').read_text();e=(d/'niji_embedded696.dart').read_text()
        for token in ['environmentTasks.run<bool>','resolveDesktopPython','setCancellation','readyMessage:', 'sdkPresent697','context.mounted','win-x64','linux-x64']:self.assertIn(token,a)
        self.assertIn('nijiTrackerEnvironment697:item',b);self.assertIn('await setupNijiTracker697(context)',c);self.assertIn('await source.startEmbedded696()',c);self.assertIn('if(installing697)',e);self.assertIn('Tracker SDK checksum mismatch',e)
        for name in ('niji_tracker697_install.py','niji_tracker697_source.zip'):self.assertIn('assets/environment/'+name,(ROOT/'Flutter/pubspec.yaml').read_text())

if __name__=='__main__':unittest.main(verbosity=2)
