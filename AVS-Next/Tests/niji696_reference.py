"""Native ABI fixture, pinned local staging and independent signal checks.
The fixture deliberately does not implement camera capture or inference.
"""
import ctypes as c, hashlib, math, random, shutil, subprocess, sys, tempfile, unittest, zipfile
from pathlib import Path
from niji676_reference import rot
ROOT=Path(__file__).resolve().parents[1]
UPSTREAM=Path('/mnt/data/nijiexpose-main.zip')
sys.path.insert(0,str(ROOT/'Tools'))
from stage_niji_tracker696 import stage,MODEL_SHA

class Blend(c.Structure):
    _fields_=[('name',c.c_char*128),('value',c.c_float)]
class Frame(c.Structure):
    _fields_=[('timestamp',c.c_int64),('face',c.c_int),('count',c.c_int),('position',c.c_float*3),('q',c.c_float*4),('blends',Blend*64)]
class Config(c.Structure):
    _fields_=[('model',c.c_char_p),('device',c.c_int),('flip',c.c_int),('preview',c.c_int),('width',c.c_int),('height',c.c_int),('fps',c.c_double),('image',c.c_char_p),('output',c.c_char_p),('overlay',c.c_char_p),('repeat',c.c_int),('key_callback',c.c_void_p),('key_context',c.c_void_p)]
class Test(unittest.TestCase):
    def test_native_abi_fixture(self):
        if not UPSTREAM.exists() or not shutil.which('g++'):self.skipTest('upstream header or C++ compiler missing')
        with tempfile.TemporaryDirectory() as td,zipfile.ZipFile(UPSTREAM) as z:
            p=Path(td);(p/'embedded.h').write_bytes(z.read('nijiexpose-main/native/tracker/embedded.h'))
            (p/'fixture.cpp').write_text(r'''#include "embedded.h"
#include <cstddef>
#include <cstring>
#include <cmath>
static_assert(sizeof(NtConfig)==88 && offsetof(NtConfig,fps)==32 && offsetof(NtConfig,key_callback)==72);
static_assert(sizeof(NtFrame)==8496 && offsetof(NtFrame,blends)==44 && sizeof(NtBlend)==132);
struct Session{int counter;};static int sessions=0;
extern "C" void* nt_start(const NtConfig* c,char*,int) noexcept {if(!c||!c->model||c->preview||c->key_callback||c->width!=640||c->height!=480||c->fps!=30)return nullptr;++sessions;return new Session{0};}
extern "C" int nt_poll(void* h,NtFrame* f,char*,int) noexcept {auto n=static_cast<Session*>(h)->counter++;if(n==0)return 1; if(n==3)return 0;*f={};f->timestamp_ms=33*n;f->face_present=n==1; if(n==1){f->blend_count=2;std::strcpy(f->blends[0].name,"eyeBlinkLeft");f->blends[0].value=.25;std::strcpy(f->blends[1].name,"GazeRightX");f->blends[1].value=-.5;f->position[0]=.1;f->quaternion[0]=.5;f->quaternion[3]=std::sqrt(.75);}return 2;}
extern "C" void nt_stop(void* h) noexcept {delete static_cast<Session*>(h);--sessions;}
extern "C" int fixture_sessions(){return sessions;}
''')
            so=p/'fixture.so';subprocess.run(['g++','-std=c++20','-shared','-fPIC','-o',str(so),str(p/'fixture.cpp')],check=True,capture_output=True)
            lib=c.CDLL(str(so));lib.nt_start.argtypes=[c.POINTER(Config),c.c_char_p,c.c_int];lib.nt_start.restype=c.c_void_p;lib.nt_poll.argtypes=[c.c_void_p,c.POINTER(Frame),c.c_char_p,c.c_int];lib.nt_stop.argtypes=[c.c_void_p]
            self.assertEqual((c.sizeof(Config),c.sizeof(Frame),c.sizeof(Blend)),(88,8496,132))
            cfg=Config();cfg.model=b'fixture';cfg.width=640;cfg.height=480;cfg.fps=30;f=Frame();err=c.create_string_buffer(4096)
            for _ in range(25):
                h=lib.nt_start(c.byref(cfg),err,len(err));self.assertTrue(h)
                try:
                    self.assertEqual(lib.nt_poll(h,c.byref(f),err,len(err)),1)
                    self.assertEqual(lib.nt_poll(h,c.byref(f),err,len(err)),2);self.assertEqual(f.face,1);self.assertEqual(f.blends[1].name,b'GazeRightX');self.assertAlmostEqual(rot(f.q)[1],60,places=4)
                    self.assertEqual(lib.nt_poll(h,c.byref(f),err,len(err)),2);self.assertEqual(f.face,0);self.assertEqual(lib.nt_poll(h,c.byref(f),err,len(err)),0)
                finally:lib.nt_stop(h)
                self.assertEqual(lib.fixture_sessions(),0)
            print('Native header ABI: 25 fixture start/poll/no-face/stop cycles')
    def test_model_stage(self):
        if not UPSTREAM.exists():self.skipTest('upstream zip missing')
        with tempfile.TemporaryDirectory() as td:
            p=Path(td);a=p/'fixture-a';b=p/'fixture-b';a.write_bytes(b'not a real library');b.write_bytes(b'not a real SDL library')
            dest=stage(p/'data','linux',a,b,UPSTREAM)
            self.assertEqual(hashlib.sha256((dest/'face_landmarker.task').read_bytes()).hexdigest(),MODEL_SHA)
            self.assertTrue((dest/'LICENSE.model.txt').is_file());self.assertTrue((dest/'libSDL3.so.0').is_file())
            with self.assertRaises(FileExistsError):stage(p/'data','linux',a,b,UPSTREAM)
            with self.assertRaises(ValueError):stage(p/'data','android',a,b,UPSTREAM)
            bad=p/'bad.zip'
            with zipfile.ZipFile(bad,'w') as z:z.writestr('nijiexpose-main/vendor/nijitrack/models/face_landmarker.task',b'wrong')
            with self.assertRaises(ValueError):stage(p/'data','windows',a,b,bad)
            self.assertFalse((p/'data/NijiTracker/windows').exists())
    def test_upstream_and_binding(self):
        if UPSTREAM.exists():
            with zipfile.ZipFile(UPSTREAM) as z:
                upstream=z.read('nijiexpose-main/native/src/tracking/ext/embedded_frame.hpp').decode()
                self.assertIn('{q[3],-q[2],q[0],-q[1]}',upstream)
        a=(ROOT/'Flutter/lib/niji_embedded696.dart').read_text();b=(ROOT/'Flutter/lib/niji_live607.dart').read_text()
        for token in ['nt_start','nt_poll','nt_stop','SDL_InitSubSystem','SDL_QuitSubSystem','..preview=0','pending=true','message==\'ack\'','<1000','frame.facePresent==0','frame.blendCount>64','modelSha','_owner=this','_commands?.send(\'stop\')','Blendshape:', 'BoneRotPitch:Head']:
            self.assertIn(token,a)
        for token in ['embedded696.close()','session.evaluate({...signals,...trackingSignals696}','!trackingActive696','embedded696.active','Embedded nijitrack','readSignals:()=>{...signals,...trackingSignals696}']:
            self.assertIn(token,b)
        rng=random.Random(696)
        for _ in range(1000):
            q=[rng.uniform(-1,1) for _ in range(4)];v=rot(q);self.assertTrue(all(math.isfinite(x) and abs(x)<=180 for x in v))
if __name__=='__main__':unittest.main(verbosity=2)
