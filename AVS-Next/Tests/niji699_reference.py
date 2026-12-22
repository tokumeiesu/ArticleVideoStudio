"""Actual AVS C++ preview helper/ABI-copy tests; MediaPipe/SDL not linked."""
import ctypes as c, importlib.util, pathlib, shutil, subprocess, tempfile, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/environment'
spec=importlib.util.spec_from_file_location('niji699_install',ASSETS/'niji_tracker697_install.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class Test(unittest.TestCase):
    def test_source_patch(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);src=m.extract_source(ASSETS/'niji_tracker697_source.zip',p/'original');patched=m.patch_preview699(src,p/'patched',ASSETS/'niji_preview699.hpp');m.patch_preview699(src,patched,ASSETS/'niji_preview699.hpp')
            code=(patched/'native/tracker/embedded.cpp').read_text();orig=(src/'native/tracker/embedded.cpp').read_text()
            self.assertNotIn('nt_preview699',orig)
            for token in ['nt_start_preview699','nt_preview699','niji::face_connections','last_preview>=std::chrono::milliseconds(100)','o.show=!avs_preview&&c->preview!=0','s.avs_latest=std::move(*frame.avs_preview)']:self.assertIn(token,code)
            (patched/'native/tracker/avs_preview699.hpp').write_text('tampered')
            with self.assertRaises(ValueError):m.patch_preview699(src,patched,ASSETS/'niji_preview699.hpp')
            print('Pinned upstream unchanged; reproducible preview patch and cache tamper guard')
    @unittest.skipUnless(shutil.which('g++'),'C++ compiler unavailable')
    def test_actual_preview_helper_and_probe(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);src=m.extract_source(ASSETS/'niji_tracker697_source.zip',p/'src');patched=m.patch_preview699(src,p/'patched',ASSETS/'niji_preview699.hpp');native=patched/'native/tracker'
            # Compile the real copy ABI function from the patched source against
            # an isolated Session containing the actual preview helper. No camera.
            cpp=(native/'embedded.cpp').read_text();abi=cpp[cpp.index('extern "C" NT_API int nt_preview699('):cpp.index('extern "C" NT_API int nt_poll(')]
            fixture=p/'fixture.cpp';fixture.write_text('#include "embedded.h"\n#include "avs_preview699.hpp"\nstruct Session{avs699::Image avs_latest;int n=0;};\n'+abi+r'''
extern "C" void* nt_start(const NtConfig*,char*,int) noexcept{return new Session;}
extern "C" void* nt_start_preview699(const NtConfig* c,char*,int) noexcept{if(!c||!c->image||c->preview||c->key_callback)return nullptr;return new Session;}
extern "C" void nt_stop(void* h) noexcept{delete static_cast<Session*>(h);}
extern "C" int nt_event(void*,const void*) noexcept{return 0;}
extern "C" int nt_devices(void(*)(int,const char*,void*),void*,char*,int) noexcept{return 0;}
extern "C" int nt_poll(void* h,NtFrame* f,char*,int) noexcept{auto s=static_cast<Session*>(h);if(s->n++)return 0;*f={};std::vector<uint8_t> rgb(256*256*3,127);s->avs_latest.capture(rgb.data(),256,256,3);return 2;}
extern "C" int fixture_capture(void* h,int w,int t,int channels){if(w<1||t<1||w>1024||t>1024||channels<1||channels>4)return 0;std::vector<uint8_t> rgb(size_t(w)*t*channels);for(int y=0;y<t;++y)for(int x=0;x<w;++x){auto i=(size_t(y)*w+x)*channels;for(int k=0;k<channels;++k)rgb[i+k]=uint8_t((x+2*y+17*k)%256);}return static_cast<Session*>(h)->avs_latest.capture(rgb.data(),w,t,channels);}
extern "C" void fixture_wire(void* h){auto& p=static_cast<Session*>(h)->avs_latest;p.line(0,0,1,1);p.dot(0,0);p.line(-1e20f,0,1,1);p.dot(NAN,0);}
''')
            sdk=p/'sdk';sdk.mkdir();so=sdk/'libnijiexpose_embedded_tracker.so';subprocess.run(['g++','-std=c++20','-shared','-fPIC','-O2','-I',str(native),str(fixture),'-o',str(so)],check=True,capture_output=True)
            shutil.copyfile(so,sdk/'libSDL3.so.0');shutil.copyfile(src/'vendor/nijitrack/models/face_landmarker.task',sdk/'face_landmarker.task')
            m.probe(sdk,'linux',True) # real Python admission against fixture ABI only
            lib=c.CDLL(str(so));lib.nt_start.argtypes=[c.POINTER(m.Config),c.c_char_p,c.c_int];lib.nt_start.restype=c.c_void_p;lib.nt_stop.argtypes=[c.c_void_p];lib.nt_preview699.argtypes=[c.c_void_p,c.POINTER(c.c_uint8),c.c_int,c.POINTER(c.c_int),c.POINTER(c.c_int)];lib.nt_preview699.restype=c.c_int;lib.fixture_capture.argtypes=[c.c_void_p,c.c_int,c.c_int,c.c_int];lib.fixture_wire.argtypes=[c.c_void_p]
            h=lib.nt_start(None,None,0);buf=(c.c_uint8*(320*240*4+8))();w=c.c_int();t=c.c_int()
            try:
                for a,b in [(1,1),(640,480),(480,640),(192,108),(1024,20),(20,1024),(320,240),(321,241)]:
                    for channels in (3,4):
                        self.assertEqual(lib.fixture_capture(h,a,b,channels),1)
                        self.assertEqual(lib.nt_preview699(h,buf,1,c.byref(w),c.byref(t)),-1)
                        n=lib.nt_preview699(h,buf,len(buf)-8,c.byref(w),c.byref(t));self.assertEqual(n,w.value*t.value*4);self.assertTrue(1<=w.value<=320 and 1<=t.value<=240)
                        for y in range(t.value):
                            for x in range(w.value):
                                v=(x*a//w.value+2*(y*b//t.value))%256;i=(y*w.value+x)*4
                                self.assertEqual(tuple(buf[i:i+4]),(v,(v+17)%256,(v+34)%256,255))
                        self.assertEqual(lib.nt_preview699(h,buf,len(buf),c.byref(w),c.byref(t)),0)
                        self.assertEqual(list(buf[-8:]),[0]*8)
                self.assertEqual(lib.fixture_capture(h,320,240,3),1);lib.fixture_wire(h);self.assertEqual(lib.nt_preview699(h,buf,len(buf),c.byref(w),c.byref(t)),320*240*4);self.assertEqual(tuple(buf[:4]),(255,0,0,255));self.assertEqual(tuple(buf[(320*240-1)*4:320*240*4]),(0,255,0,255))
                self.assertEqual(lib.fixture_capture(h,10,10,2),0)
            finally:lib.nt_stop(h)
            print('16 actual C++ RGB/RGBA resize cases, bounded line/dot, undersized copy and consume-once; synthetic probe through compiled fixture')
    def test_integration(self):
        d=ROOT/'Flutter/lib';a=(d/'niji_embedded696.dart').read_text();b=(d/'niji_preview699.dart').read_text();g=(d/'niji_live607.dart').read_text();e=(d/'environment_niji_tracker697.dart').read_text()
        for token in ['nt_start_preview699','nt_preview699','_clearPreview699','320*240*4','previewFrames699','Uint8List.fromList','previewSha256','-preview699']:self.assertIn(token,a)
        for token in ['ui.ImageDescriptor.raw','_pending=frame','epoch==_epoch','old?.dispose()','_sub?.cancel()','RawImage','BoxFit.contain']:self.assertIn(token,b)
        self.assertIn('NijiPreview699(key:ObjectKey(tracker)',g);self.assertIn("'--preview'",e);self.assertIn('niji_preview699.hpp',e)
        self.assertIn('assets/environment/niji_preview699.hpp',(ROOT/'Flutter/pubspec.yaml').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
