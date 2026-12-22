"""Test actual helper frame packing and staging; no portal or Pulse server claim."""
import ast,io,random,sys,tempfile,unittest,importlib.util
from pathlib import Path
from types import SimpleNamespace
ROOT=Path(__file__).resolve().parents[1]
HELPER=ROOT/'Adapters/Linux/avs_wayland_capture344.py'
class LinuxCapture(unittest.TestCase):
 def test_actual_rgba_row_packing(self):
  # Execute the exact helper function against mapped-buffer fixtures, not a second implementation.
  tree=ast.parse(HELPER.read_text());node=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='write_frame')
  output=io.BytesIO();layout=SimpleNamespace(offset=[0],stride=[0]);mapping=SimpleNamespace(data=b'');unmaps=[]
  ns={'GstVideo':SimpleNamespace(buffer_get_video_meta=lambda _:layout),'Gst':SimpleNamespace(MapFlags=SimpleNamespace(READ=1)),'sys':SimpleNamespace(stdout=SimpleNamespace(buffer=output)),'CaptureFailure':ValueError}
  exec(compile(ast.Module(body=[node],type_ignores=[]),str(HELPER),'exec'),ns)
  rng=random.Random(344)
  for _ in range(1000):
   w,h=rng.randint(1,32),rng.randint(1,32);stride=w*4+rng.randint(0,64);offset=rng.randint(0,20);rows=[rng.randbytes(w*4) for _ in range(h)];layout.offset=[offset];layout.stride=[stride];mapping.data=b'\0'*offset+b''.join(row+b'\xcd'*(stride-w*4) for row in rows)
   buffer=SimpleNamespace(map=lambda _: (True,mapping),unmap=lambda m:unmaps.append(m));sample=SimpleNamespace(get_buffer=lambda:buffer)
   output.seek(0);output.truncate();ns['write_frame'](sample,w,h);self.assertEqual(output.getvalue(),b''.join(rows))
  self.assertEqual(len(unmaps),1000);mapping.data=b''
  with self.assertRaises(ValueError):ns['write_frame'](sample,w,h)
  self.assertEqual(len(unmaps),1001)
 def test_build_staging(self):
  sys.path.insert(0,str(ROOT/'Tools'));spec=importlib.util.spec_from_file_location('linux344',ROOT/'Adapters/Linux/build_adapter.py');mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
  with tempfile.TemporaryDirectory() as work:
   root=Path(work);app=root/'app';core=root/'Core';linux=app/'linux';linux.mkdir(parents=True);(core/'target/release').mkdir(parents=True);(core/'target/release/libavs_ffi.so').write_bytes(b'fixture');(linux/'CMakeLists.txt').write_text('set(INSTALL_BUNDLE_LIB_DIR lib)\n')
   ctx=SimpleNamespace(source=ROOT,app=app,core=core,target='linux');mod.prepare(ctx);self.assertEqual((linux/'avs_native/avs_wayland_capture344.py').read_bytes(),HELPER.read_bytes());self.assertIn('install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/avs_native/avs_wayland_capture344.py"',(linux/'CMakeLists.txt').read_text())
   exe=app/'build/linux/x64/release/bundle/avs_next';exe.parent.mkdir(parents=True);exe.write_bytes(b'fixture');lib=exe.parent/'lib';lib.mkdir();(lib/'libavs_ffi.so').write_bytes(b'fixture')
   with self.assertRaisesRegex(RuntimeError,'helper not packaged'):mod.verify(ctx)
   (lib/HELPER.name).write_bytes(HELPER.read_bytes())
   pulse=ROOT/'Adapters/Linux/avs_pulse_capture780.py';self.assertEqual((linux/'avs_native'/pulse.name).read_bytes(),pulse.read_bytes())
   with self.assertRaisesRegex(RuntimeError,'PulseAudio capture helper not packaged'):mod.verify(ctx)
   (lib/pulse.name).write_bytes(pulse.read_bytes());self.assertEqual(mod.verify(ctx),exe)
 def test_wiring(self):
  h=HELPER.read_text();a=(ROOT/'Flutter/lib/platform/linux_capture_adapter.dart').read_text();c=(ROOT/'Flutter/lib/platform/capture_adapter.dart').read_text();l=(ROOT/'Flutter/lib/live_capture.dart').read_text();ui=(ROOT/'Flutter/lib/main.dart').read_text()
  compile(h,str(HELPER),'exec')
  for token in ['CreateSession','SelectSources','OpenPipeWireRemote','"multiple": GLib.Variant("b", False)','format=RGBA','max-buffers=2','close_object(connection, session, SESSION)','signal.SIGTERM','properties.get("source_type", source_type) != source_type']:self.assertIn(token,h)
  for token in ["['list','short','sources']","'-f','pulse','-i',device.endpoint","'-ar','48000','-ac','2'","'/usr/bin/python3'",'runInShell:false','devices.any((d)=>d.endpoint==device.endpoint)']:self.assertIn(token,a)
  self.assertIn('if(waylandCapture)return openWaylandCapture(portalMode)',c);self.assertIn('waylandCapture?145:8',l);self.assertIn('s.first.future.then',l);self.assertIn('if(!s.closed)await _openDesktopAudio',l);self.assertIn('s.audioStartedAt>=0',l);self.assertIn('discoverLinuxCaptureAudio()',ui);self.assertIn('アプリ専用音声ではありません',ui)
if __name__=='__main__':unittest.main()
