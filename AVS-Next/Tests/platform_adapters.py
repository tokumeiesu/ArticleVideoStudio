#!/usr/bin/env python3
"""SDK-free tests of 5 target staging and build routing; not native builds."""
import unittest,tempfile,sys,hashlib,os,json,zipfile,shutil
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
import build as b

def inventory(root):return {p.relative_to(root).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in root.rglob('*') if p.is_file()}
class Adapters(unittest.TestCase):
 def test_five_common_gui_staging(self):
  before=inventory(ROOT)
  with tempfile.TemporaryDirectory() as t:
   for target in b.TARGETS:
    with self.subTest(target=target):
     folder,spec,mod=b.load_adapter(target);app=Path(t)/target;app.mkdir()
     b.stage_gui(ROOT,app,folder)
     self.assertEqual(spec['target'],target);self.assertEqual(spec['abi'],1)
     self.assertEqual((app/'lib/platform/native_library.dart').read_bytes(),(folder/'native_library.dart').read_bytes())
     caps=(app/'lib/platform/native_library.dart').read_text()
     self.assertIn('dawLegacyWorkerSupported=>'+str(target in ('windows','linux','macos')).lower(),caps)
     self.assertIn("environmentEmbeddedPythonPlatform=>'"+({'windows':'win32','linux':'linux','macos':'darwin'}.get(target,'unsupported'))+"'",caps)
     self.assertIn('environmentEmbeddedPythonSupported=>'+('environmentLlamaRid!=null' if target in ('windows','linux','macos') else 'false'),caps)
     self.assertIn('environmentEmbeddedPythonProcessEnvironment',caps)
     self.assertIn('dawLegacyMidiWorkerSupported=>'+str(target in ('windows','linux')).lower(),caps)
     self.assertIn('dawSoundFontSourcePathCopySupported=>'+str(target in ('windows','linux','macos')).lower(),caps)
     self.assertIn('nijiMobileLifecycle=>'+str(target in ('android','ios')).lower(),caps)
     self.assertIn('windowsShellFilePickerSupported=>'+str(target=='windows').lower(),caps)
     self.assertIn('nativePathCaseInsensitive=>'+('Platform.isWindows' if target=='android' else str(target=='windows').lower()),caps)
     self.assertIn("nijiTrackerPlatform697=>'"+target+"'",caps)
     self.assertIn('nijiTrackerLinuxDeps697=>'+str(target=='linux').lower(),caps)
     self.assertIn("dawNativeMidiTransport=>'"+({'android':'channel','ios':'ffi','macos':'ffi'}.get(target,'none'))+"'",caps)
     self.assertTrue(all(callable(getattr(mod,n)) for n in ('prepare','build','verify')))
     for f in (ROOT/'Flutter/lib').rglob('*.dart'):
      rel=f.relative_to(ROOT/'Flutter')
      if rel.as_posix()!='lib/platform/native_library.dart':self.assertEqual(f.read_bytes(),(app/rel).read_bytes())
  self.assertEqual(before,inventory(ROOT))
 def test_no_os_branch_in_common_gui(self):
  for p in (ROOT/'Flutter/lib').rglob('*.dart'):
   if p.relative_to(ROOT/'Flutter/lib').parts[0]=='platform':continue
   self.assertNotIn('Platform.is',p.read_text(encoding='utf8'),str(p))
  self.assertFalse((ROOT/'UniversalManager').exists())
 def test_desktop_candidate_missing_library(self):
  from adapter_support import verify_desktop
  with tempfile.TemporaryDirectory() as t:
   app=Path(t);p=app/'build/linux/x64/release/bundle';p.mkdir(parents=True);(p/'avs_next').write_bytes(b'exe')
   ctx=SimpleNamespace(app=app,target='linux')
   with self.assertRaises(RuntimeError):verify_desktop(ctx,'libavs_ffi.so','avs_next')
   (p/'lib').mkdir();(p/'lib/libavs_ffi.so').write_bytes(b'lib')
   self.assertEqual(verify_desktop(ctx,'libavs_ffi.so','avs_next'),p/'avs_next')
 def test_android_requires_both_abis(self):
  _,_,a=b.load_adapter('android')
  verify_tracker=patch.object(a,'verify_niji703',lambda z:None);verify_tracker.start();self.addCleanup(verify_tracker.stop)
  with tempfile.TemporaryDirectory() as t:
   app=Path(t);apk=app/'build/app/outputs/flutter-apk/app-release.apk';apk.parent.mkdir(parents=True)
   with zipfile.ZipFile(apk,'w') as z:
    z.writestr('AndroidManifest.xml',b'\x03\x00\x08\x00')
    z.writestr('classes.dex',b'dex\n039\x00')
    z.writestr('lib/arm64-v8a/libavs_ffi.so','lib')
   with self.assertRaises(RuntimeError):a.verify(SimpleNamespace(app=app,work=app))
   with zipfile.ZipFile(apk,'a') as z:z.writestr('lib/x86_64/libavs_ffi.so','lib')
   with self.assertRaises(RuntimeError):a.verify(SimpleNamespace(app=app,work=app))
   with zipfile.ZipFile(apk,'a') as z:
    for abi in ('arm64-v8a','x86_64'):
     z.writestr(f'lib/{abi}/libavs_android_video.so','bridge');z.writestr(f'lib/{abi}/libavs_gpu_preview381.so','bridge')
   with self.assertRaises(RuntimeError):a.verify(SimpleNamespace(app=app,work=app))
   with zipfile.ZipFile(apk,'a') as z:
    for lib in ('libpython3.14.so','libavs_python_validation.so','libavs_comfy_probe496.so'):z.writestr('lib/arm64-v8a/'+lib,'bridge')
    z.writestr('assets/avs-python-e10a.zip',b'fixture');z.writestr('assets/avs-python-e10a.zip.sha256',hashlib.sha256(b'fixture').hexdigest()+'\n')
   with self.assertRaises(RuntimeError):a.verify(SimpleNamespace(app=app,work=app))
   with zipfile.ZipFile(apk,'a') as z:
    z.writestr('lib/arm64-v8a/libavs_whisper_e10d.so',b'\x7fELF\x02\x01'+bytes(12)+b'\xb7\x00');z.writestr('assets/avs-whisper-LICENSE.txt','fixture');z.writestr('assets/avs-whisper-commit.txt',a.whisper272().COMMIT)
   with self.assertRaises(RuntimeError):a.verify(SimpleNamespace(app=app,work=app))
   with zipfile.ZipFile(apk,'a') as z:
    z.writestr('lib/arm64-v8a/libavs_llama274.so',b'\x7fELF\x02\x01'+bytes(10)+b'\x03\x00\xb7\x00');z.writestr('assets/avs-llama-LICENSE.txt','fixture');z.writestr('assets/avs-llama-commit.txt',a.llama274().COMMIT)
   with self.assertRaises(RuntimeError):a.verify(SimpleNamespace(app=app,work=app))
   with zipfile.ZipFile(apk,'a') as z:
    for lib in a.voice275().LIBS:z.writestr('lib/arm64-v8a/'+lib,b'\x7fELF\x02\x01'+bytes(10)+b'\x03\x00\xb7\x00')
    z.writestr('assets/'+a.voice275().ASSET,b'fixture');z.writestr('assets/'+a.voice275().ASSET+'.sha256',hashlib.sha256(b'fixture').hexdigest()+'\n');z.writestr('assets/VOICEVOX-LICENSES.zip','fixture');z.writestr('assets/VOICEVOX-LICENSE-SOURCES.txt','fixture')
   with self.assertRaises(RuntimeError):a.verify(SimpleNamespace(app=app,work=app))
   import runpy
   with zipfile.ZipFile(apk,'a') as z:
    runpy.run_path(str(ROOT/'Tests/environment289_android_diffusion.py'))['add_apk'](z)
    z.writestr('assets/'+a.diffusion291().RECEIPT,json.dumps({'status':'not-bundled','reason':'missing-prerequisites'}))
    for name in (a.llama274().GPU_RECEIPT,a.whisper272().GPU_RECEIPT):z.writestr('assets/'+name,json.dumps({'status':'not-bundled','reason':'missing-prerequisites'}))
   self.assertEqual(a.verify(SimpleNamespace(app=app,work=app)),apk)
   with zipfile.ZipFile(apk,'a') as z:z.writestr('lib/arm64-v8a/libavs_openutau.so','unverified')
   with self.assertRaisesRegex(RuntimeError,'Unverified OpenUtau'):a.verify(SimpleNamespace(app=app,work=app))
 def test_apple_host_guard(self):
  with patch.object(b.platform,'system',return_value='Windows'):
   for t in ('ios','macos'):
    with self.assertRaisesRegex(RuntimeError,'Use Universal Manager with its Apple WSL/xtool route'):b.build(t,'build')
 def test_pipeline_isolation_and_dispatch(self):
  # Simulate only tools and target adapter actions; do not claim compilation.
  with tempfile.TemporaryDirectory() as t:
   source=Path(t)/'Source';shutil.copytree(ROOT,source);before=inventory(source)
   for target in b.TARGETS:
    with self.subTest(target=target):
     folder=source/'Adapters'/b.TARGETS[target];_,spec,_=b.load_adapter(target)
     events=[]
     def run(*args,cwd=None):
      events.append(tuple(map(str,args)))
      if 'create' in args:Path(args[-1]).mkdir()
     def prepare(ctx):
      self.assertTrue((ctx.work/'Tests/foundation-fixture.json').is_file());self.assertTrue((ctx.core/'Cargo.toml').is_file())
      self.assertEqual(os.environ['CARGO_TARGET_DIR'],str(ctx.core/'target'));events.append(('prepare',ctx.target))
     def build(ctx):events.append(('build',ctx.target))
     def verify(ctx):
      p=ctx.app/'fake-artifact';p.write_text('not a real build');return p
     fake=SimpleNamespace(prepare=prepare,build=build,verify=verify)
     host={'windows':'Windows','linux':'Linux','android':'Linux','macos':'Darwin','ios':'Darwin'}[target]
     old=os.environ.get('CARGO_TARGET_DIR')
     def simulated_adapter(_):
      # build() reloads its helpers before dispatch. Mock only external tool steps.
      for module,name,value in [('build_preflight','admit',None),('build_speed','host_rust',True),('build_speed','flutter_pub',True)]:
       mocks.enter_context(patch.object(sys.modules[module],name,return_value=value))
      return folder,spec,fake
     from contextlib import ExitStack
     with ExitStack() as mocks,patch.object(b,'ROOT',source),patch.object(b,'load_adapter',side_effect=simulated_adapter),patch.object(b.platform,'system',return_value=host),patch.object(b,'run',side_effect=run),patch.object(b,'executable',side_effect=lambda n:n):b.build(target,'build')
     self.assertEqual(old,os.environ.get('CARGO_TARGET_DIR'))
     self.assertIn(('prepare',target),events);self.assertIn(('build',target),events)
     self.assertEqual(before,inventory(source))
     candidates=list((source.parent/'BuildWork').glob(target+'-*/candidate.json'));self.assertEqual(len(candidates),1)
     self.assertFalse(json.loads(candidates[0].read_text())['runtimeVerified'])
if __name__=='__main__':unittest.main(verbosity=2)
