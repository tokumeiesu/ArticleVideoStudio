"""Actual generated C++ layer selection ABI with fixture session (not camera/MediaPipe)."""
import ctypes as c, importlib.util, pathlib, shutil, subprocess, tempfile, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/environment'
spec=importlib.util.spec_from_file_location('niji700_install',ASSETS/'niji_tracker697_install.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class Test(unittest.TestCase):
    def test_patch_and_cache(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);src=m.extract_source(ASSETS/'niji_tracker697_source.zip',p/'original');old=m.patch_preview699(src,p/'old',ASSETS/'niji_preview699.hpp');new=m.patch_preview699(src,p/'new',ASSETS/'niji_preview699.hpp',True)
            self.assertNotIn('nt_preview700',(old/'native/tracker/embedded.cpp').read_text())
            code=(new/'native/tracker/embedded.cpp').read_text();self.assertIn('packet.avs_wire=std::move(wire)',code);self.assertIn('s.avs_wire_latest=std::move(*frame.avs_wire)',code)
            m.patch_preview699(src,new,ASSETS/'niji_preview699.hpp',True)
            (new/'native/tracker/embedded.cpp').write_text('tampered')
            with self.assertRaises(ValueError):m.patch_preview699(src,new,ASSETS/'niji_preview699.hpp',True)
    @unittest.skipUnless(shutil.which('g++'),'C++ compiler unavailable')
    def test_actual_layers_and_probe(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);src=m.extract_source(ASSETS/'niji_tracker697_source.zip',p/'src');native=m.patch_preview699(src,p/'patched',ASSETS/'niji_preview699.hpp',True)/'native/tracker'
            cpp=(native/'embedded.cpp').read_text();abi=cpp[cpp.index('extern "C" NT_API int nt_preview700('):cpp.index('extern "C" NT_API int nt_poll(')]
            fixture=p/'fixture.cpp';fixture.write_text('#include "embedded.h"\n#include "avs_preview699.hpp"\nstruct Session{avs699::Image avs_latest,avs_wire_latest;int n=0;};\n'+abi+r'''
extern "C" void* nt_start(const NtConfig*,char*,int) noexcept{return new Session;}
extern "C" void* nt_start_preview699(const NtConfig* c,char*,int) noexcept{if(!c||!c->image||c->preview||c->key_callback)return nullptr;return new Session;}
extern "C" void nt_stop(void* h) noexcept{delete static_cast<Session*>(h);}
extern "C" int nt_event(void*,const void*) noexcept{return 0;}
extern "C" int nt_devices(void(*)(int,const char*,void*),void*,char*,int) noexcept{return 0;}
void capture(Session* s,int w,int h,bool lines){std::vector<uint8_t> rgb(size_t(w)*h*3,127);s->avs_latest.capture(rgb.data(),w,h,3);s->avs_wire_latest=s->avs_latest;auto& wire=s->avs_wire_latest;for(size_t i=0;i<wire.rgba.size();i+=4)wire.rgba[i]=wire.rgba[i+1]=wire.rgba[i+2]=0;if(lines){wire.line(0,0,1,1);wire.dot(0,0);}}
extern "C" int nt_poll(void* h,NtFrame* f,char*,int) noexcept{auto s=static_cast<Session*>(h);if(s->n++)return 0;*f={};capture(s,256,256,false);return 2;}
extern "C" void fixture_capture(void* h,int w,int t,int lines){capture(static_cast<Session*>(h),w,t,lines!=0);}
''')
            sdk=p/'sdk';sdk.mkdir();so=sdk/'libnijiexpose_embedded_tracker.so';subprocess.run(['g++','-std=c++20','-shared','-fPIC','-O2','-I',str(native),str(fixture),'-o',str(so)],check=True,capture_output=True)
            shutil.copyfile(so,sdk/'libSDL3.so.0');shutil.copyfile(src/'vendor/nijitrack/models/face_landmarker.task',sdk/'face_landmarker.task')
            m.probe(sdk,'linux',True,True)
            lib=c.CDLL(str(so));lib.nt_start.argtypes=[c.POINTER(m.Config),c.c_char_p,c.c_int];lib.nt_start.restype=c.c_void_p;lib.nt_stop.argtypes=[c.c_void_p];lib.nt_preview700.argtypes=[c.c_void_p,c.POINTER(c.c_uint8),c.c_int,c.POINTER(c.c_int),c.POINTER(c.c_int),c.c_int];lib.nt_preview700.restype=c.c_int;lib.fixture_capture.argtypes=[c.c_void_p,c.c_int,c.c_int,c.c_int]
            h=lib.nt_start(None,None,0);buf=(c.c_uint8*(320*240*4+8))();w=c.c_int();t=c.c_int();cases=0
            try:
                for size in (1,2,17,160,240,320):
                    for lines in (0,1):
                        for flags in range(4):
                            lib.fixture_capture(h,size,size,lines)
                            self.assertEqual(lib.nt_preview700(h,buf,len(buf),c.byref(w),c.byref(t),4),-1)
                            self.assertEqual(lib.nt_preview700(h,buf,1,c.byref(w),c.byref(t),flags),-1)
                            n=lib.nt_preview700(h,buf,len(buf)-8,c.byref(w),c.byref(t),flags);self.assertEqual(n,w.value*t.value*4);self.assertEqual(w.value,t.value)
                            base=(127,127,127,255) if flags&1 else (0,0,0,255)
                            for y in range(t.value):
                                for x in range(w.value):
                                    want=((255,0,0,255) if x==0 else (0,255,0,255)) if lines and flags&2 and x==y else base
                                    i=(y*w.value+x)*4;self.assertEqual(tuple(buf[i:i+4]),want)
                            self.assertEqual(lib.nt_preview700(h,buf,len(buf),c.byref(w),c.byref(t),flags),0);self.assertEqual(list(buf[-8:]),[0]*8);cases+=1
            finally:lib.nt_stop(h)
            print(f'{cases} actual C++ layer combinations; every pixel compared, invalid flags/capacity, consume-once, 4-mode synthetic probe fixture')
    def test_integration(self):
        d=ROOT/'Flutter/lib';a=(d/'niji_embedded696.dart').read_text();b=(d/'niji_preview699.dart').read_text();e=(d/'environment_niji_tracker697.dart').read_text()
        for token in ['nt_preview700','message[5]==_previewMode700','message[6]==_previewRevision700','_clearPreview699(); // invalidate','previewControls700','controlsRecipe','Abi.windowsX64','Abi.linuxX64']:self.assertIn(token,a)
        for token in ['Video (V)','Wire (W)','Text (T)','Blendshape (B)','_focus700.requestFocus()','diagnosticSignals700','KeyDownEvent']:self.assertIn(token,b)
        for token in ["'--controls'",'controlsSdkPresent700','build700-']:self.assertIn(token,e)
if __name__=='__main__':unittest.main(verbosity=2)
