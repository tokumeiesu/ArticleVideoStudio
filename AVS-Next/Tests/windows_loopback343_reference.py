"""Host wiring/staging checks, not a Windows WASAPI runtime test."""
from pathlib import Path
import unittest, tempfile, sys, importlib.util
from types import SimpleNamespace
ROOT=Path(__file__).resolve().parents[1]
class Loopback(unittest.TestCase):
 def test_adapter_build_staging(self):
  sys.path.insert(0,str(ROOT/'Tools'))
  spec=importlib.util.spec_from_file_location('win343',ROOT/'Adapters/Windows/build_adapter.py');mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
  with tempfile.TemporaryDirectory() as work:
   root=Path(work);app=root/'app';core=root/'Core';win=app/'windows';win.mkdir(parents=True);(core/'target/release').mkdir(parents=True);(core/'target/release/avs_ffi.dll').write_bytes(b'fixture');cmake=win/'CMakeLists.txt';cmake.write_text('set(INSTALL_BUNDLE_LIB_DIR ".")\nset(BINARY_NAME avs_next)\n')
   ctx=SimpleNamespace(source=ROOT,app=app,core=core,target='windows');mod.prepare(ctx)
   self.assertEqual((win/'avs_native/AvsProcessLoopback343.cpp').read_bytes(),(ROOT/'Adapters/Windows/AvsProcessLoopback343.cpp').read_bytes());self.assertIn('add_dependencies(${BINARY_NAME} avs_process_loopback)',cmake.read_text());self.assertIn('install(TARGETS avs_process_loopback',cmake.read_text())
   exe=app/'build/windows/x64/runner/Release/avs_next.exe';exe.parent.mkdir(parents=True);exe.write_bytes(b'fixture');(exe.parent/'avs_ffi.dll').write_bytes(b'fixture')
   with self.assertRaisesRegex(RuntimeError,'helper not packaged'):mod.verify(ctx)
   (exe.parent/'avs_process_loopback.exe').write_bytes(b'fixture');self.assertEqual(mod.verify(ctx),exe)
 def test_native_and_gui_contract(self):
  c=(ROOT/'Adapters/Windows/AvsProcessLoopback343.cpp').read_text();d=(ROOT/'Flutter/lib/platform/windows_capture_adapter.dart').read_text();l=(ROOT/'Flutter/lib/live_capture.dart').read_text();ui=(ROOT/'Flutter/lib/main.dart').read_text()
  for x in ['VIRTUAL_AUDIO_DEVICE_PROCESS_LOOPBACK','PROCESS_LOOPBACK_MODE_INCLUDE_TARGET_PROCESS_TREE','TargetProcessId=targetPid','safeTree(targetPid,ownerPid)','targetPid==ownerPid','WaitForMultipleObjects(3,waitActivation,FALSE,8000)','AUDCLNT_BUFFERFLAGS_SILENT','format.nSamplesPerSec=48000','format.nChannels=2','format.wBitsPerSample=16','client->Stop()','AVS_LOOPBACK_READY']:self.assertIn(x,c)
  self.assertLess(c.index('hr=capture->ReleaseBuffer(frames)'),c.index('!output(out,pcm.data()'))
  for x in ['windowsProcessAudioAvailable','if(!captureWindowValid(window))','[window.processId.toString(),pid.toString()]','runInShell:false']:self.assertIn(x,d)
  self.assertIn('processAudioDevice(window)',ui);self.assertIn('audioIndex==-2',ui);self.assertIn('windowIndex<0&&audioIndex==-2',ui);self.assertIn('audioDevice.processWindow==null',l);self.assertIn("s.audioState='waiting'",l);self.assertIn('window.processId!=processWindow.processId',l)
 def test_tree_reference(self):
  def safe(parents,target,owner):
   if target not in parents or owner not in parents:return False
   for _ in range(len(parents)+1):
    if owner==target:return False
    if owner not in parents or parents[owner]==0:return True
    if parents[owner]==owner:return False
    owner=parents[owner]
   return False
  p={1:0,2:1,3:2,4:3,5:1,6:5};self.assertFalse(safe(p,2,4));self.assertFalse(safe(p,4,4));self.assertTrue(safe(p,5,4));self.assertFalse(safe({1:2,2:1,3:0},3,1));self.assertFalse(safe(p,999,4))
if __name__=='__main__':unittest.main()
