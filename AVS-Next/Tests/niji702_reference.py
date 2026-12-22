"""Actual installer source adaptation and Apple build settings; no macOS SDK here."""
import importlib.util, pathlib, plistlib, subprocess, sys, tempfile, unittest, zipfile
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSETS=ROOT/'Flutter/assets/environment'
spec=importlib.util.spec_from_file_location('niji702',ASSETS/'niji_tracker697_install.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
sys.path.insert(0,str(ROOT/'Tools'))
from adapter_support import enable_apple_local_speech
class Test(unittest.TestCase):
    def test_host_matrix_and_pinned_recipe(self):
        for osname,arch,sysplat in [('windows','AMD64','win32'),('linux','x86_64','linux'),('macos','arm64','darwin')]:
            self.assertTrue(m.host_supported702(osname,arch,sysplat,64))
            self.assertFalse(m.host_supported702(osname,arch,sysplat,32))
        for args in [('macos','x86_64','darwin',64),('macos','arm64','linux',64),('linux','arm64','linux',64),('windows','AMD64','darwin',64),('ios','arm64','darwin',64)]:self.assertFalse(m.host_supported702(*args))
        with tempfile.TemporaryDirectory() as tmp:
            b=pathlib.Path(tmp);source=m.extract_source(ASSETS/'niji_tracker697_source.zip',b/'src');preview=m.patch_preview699(source,b/'preview',ASSETS/'niji_preview699.hpp',True)
            dest=m.patch_macos702(preview,b/'macos');self.assertEqual(m.patch_macos702(preview,dest),dest)
            different=[f.relative_to(preview).as_posix() for f in preview.rglob('*') if f.is_file() and f.read_bytes()!=(dest/f.relative_to(preview)).read_bytes()];self.assertEqual(different,['CMakeLists.txt'])
            text=(dest/'CMakeLists.txt').read_text();self.assertIn('CMAKE_OSX_ARCHITECTURES STREQUAL "arm64"',text);self.assertIn('SDL_FRAMEWORK OFF',text);self.assertIn('add_subdirectory(native/tracker)',text);self.assertIn('URL_HASH',text)
            recipe=(dest/'native/tracker/NijitrackSource.cmake').read_text();self.assertIn('The pinned nijitrack macOS source recipe supports arm64',recipe);self.assertIn('mediapipe_tracking_linkopts.txt',recipe)
            self.assertIn('nt_preview700',(dest/'native/tracker/embedded.cpp').read_text())
            (dest/'LICENSE').write_text('tampered')
            with self.assertRaisesRegex(ValueError,'cache modified'):m.patch_macos702(preview,dest)
        print('Native host matrix, source patch/cache and pinned Apple recipe checked')
    def test_relocate_and_reject(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=pathlib.Path(tmp);t,d=(root/n for n in m.NAMES['macos']);old='@rpath/libSDL3.0.dylib';new='@loader_path/'+d.name
            t.write_bytes(b'fixture');d.write_bytes(b'fixture')
            calls=[];relocated=False;arch='arm64';extra=''
            def inspect(args,**kw):
                if args[0]=='lipo':return arch+'\n'
                if args[1]=='-D':return str(d)+':\n'+old+'\n'
                name=pathlib.Path(args[-1]).name
                deps=['@loader_path/'+name] if relocated else ['@rpath/'+name]
                if name==t.name:deps.append(new if relocated else old)
                if extra and relocated:deps.append(extra)
                return name+':\n'+''.join('\t'+dep+' (compatibility version 1.0.0, current version 1.0.0)\n' for dep in deps+['/usr/lib/libSystem.B.dylib'])
            def run(args,*unused):
                nonlocal relocated
                calls.append(args)
                if args[0]=='install_name_tool' and args[-1]==str(t):relocated=True
            with patch.object(m.subprocess,'check_output',side_effect=inspect),patch.object(m,'run',side_effect=run):
                m.macos_relocate702(root,t,d,root/'log',root/'cancel')
                self.assertEqual([a[0] for a in calls],['install_name_tool','install_name_tool','codesign','codesign','codesign','codesign'])
                self.assertIn(old,calls[1]);self.assertIn(new,calls[1]);self.assertEqual(calls[2][1:4],['--force','--sign','-']);self.assertEqual(calls[3][1:3],['--verify','--strict'])
                calls.clear();relocated=False;arch='x86_64'
                with self.assertRaisesRegex(ValueError,'arm64 dylib'):m.macos_relocate702(root,t,d,root/'log',root/'cancel')
                self.assertEqual(calls,[])
                arch='arm64';extra='/opt/homebrew/lib/libunshipped.dylib';relocated=False
                with self.assertRaisesRegex(ValueError,'non-portable'):m.macos_relocate702(root,t,d,root/'log',root/'cancel')
                self.assertEqual(len(calls),2)
        print('Mach-O relocation/signature command ordering and dependency rejection (mocked tools)')
    def test_permissions_and_integration(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=pathlib.Path(tmp);folder=base/'macos/Runner';folder.mkdir(parents=True)
            for name in ('Info.plist','DebugProfile.entitlements','Release.entitlements'):(folder/name).write_bytes(plistlib.dumps({'existing':True,'com.apple.security.app-sandbox':True}))
            enable_apple_local_speech(base,'macos');enable_apple_local_speech(base,'macos')
            self.assertTrue(plistlib.loads((folder/'Info.plist').read_bytes())['NSCameraUsageDescription'])
            for name in ('DebugProfile.entitlements','Release.entitlements'):
                data=plistlib.loads((folder/name).read_bytes());self.assertTrue(data['existing']);self.assertTrue(data['com.apple.security.app-sandbox']);self.assertTrue(data['com.apple.security.device.camera']);self.assertNotIn('com.apple.security.cs.disable-library-validation',data)
        objc=(ROOT/'Adapters/Apple/avs_native/macos/Classes/AvsTrackerPermission702.m').read_text();pod=(ROOT/'Adapters/Apple/avs_native/macos/avs_native.podspec').read_text();dart=(ROOT/'Flutter/lib/niji_embedded696.dart').read_text();env=(ROOT/'Flutter/lib/environment_niji_tracker697.dart').read_text()
        for tok in ('authorizationStatusForMediaType','AVAuthorizationStatusDenied','dispatch_get_main_queue()','requestAccessForMediaType'):self.assertIn(tok,objc)
        self.assertIn('-Wl,-u,_avs_macos_tracker_permission702',pod);self.assertIn('Abi.macosArm64',dart);self.assertIn('osx-arm64',env);self.assertIn('await _cameraPermission702();\n      if(_stopping||_closed){_finish();return;}',dart);self.assertIn('macOS requires the verified preview controls SDK',dart)
        self.assertIn("'_avs_macos_tracker_permission702' not in symbols",(ROOT/'Tools/adapter_support.py').read_text())
        print('Actual plist mutation and camera permission/link wiring checked; no camera used')
if __name__=='__main__':unittest.main(verbosity=2)
