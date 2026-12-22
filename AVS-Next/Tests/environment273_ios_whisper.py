"""Actual old Apple C bridge + common C++ job host tests with fixture API.
No iOS SDK, actual official model inference, or signature verification.
"""
import ctypes as C, hashlib,json,os, pathlib,plistlib,shutil,struct,subprocess,sys,tempfile,unittest
from types import SimpleNamespace
import environment272_android_whisper as android
ROOT=android.ROOT;A=ROOT/'Adapters/iOS';LEG=ROOT.parent/'Source/Common/OsAdapters/Apple';sys.path.insert(0,str(A));import whisper_build273 as b,ios_ditto as d
# Adapt the fixture header for true C linkage without changing callback ABI.
HEADER=android.HEADER.replace('#include <cstdint>','#include <stdint.h>\n#include <stdbool.h>\n#ifdef __cplusplus\nextern "C" {\n#endif').replace('struct whisper_state{};','struct whisper_state{int unused;};').replace('bool use_gpu=true;','bool use_gpu;').replace('whisper_context_params whisper_context_default_params();','typedef struct whisper_context whisper_context; typedef struct whisper_state whisper_state; typedef struct whisper_context_params whisper_context_params; typedef struct whisper_full_params whisper_full_params;\nwhisper_context_params whisper_context_default_params(void);').replace('void(*progress_callback)(whisper_context*,whisper_state*,int,void*)','void(*progress_callback)(struct whisper_context*,struct whisper_state*,int,void*)')+'\n#ifdef __cplusplus\n}\n#endif\n'

def thin(platform=2,minimum=0x100000,kind=6):
    cmd=struct.pack('<6I',0x32,24,platform,minimum,0x001b0000,0)
    return struct.pack('<8I',0xfeedfacf,d.ARM64,0,kind,1,len(cmd),0,0)+cmd

class Native(android.Tests):
    @classmethod
    def setUpClass(cls):
        cls.temp=tempfile.TemporaryDirectory(prefix='avs-whisper273-');cls.work=pathlib.Path(cls.temp.name);w=cls.work
        (w/'whisper.h').write_text(HEADER);(w/'fixture.cpp').write_text(android.FIXTURE)
        obj=w/'apple.o';subprocess.run(['cc','-std=c11','-fPIC','-I'+str(w),'-c',str(A/'AvsWhisper340.c'),'-o',str(obj)],check=True)
        lib=w/'bridge.so';subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_WHISPER_APPLE=1','-I'+str(w),str(obj),str(ROOT/'Core/native_whisper/AvsWhisperJob272.cpp'),str(w/'fixture.cpp'),'-o',str(lib)],check=True)
        cls.lib=C.CDLL(str(lib));cls.run_native=cls.lib.avs_whisper_job272;cls.run_native.argtypes=[C.c_char_p]*4;cls.run_native.restype=C.c_int
        assert cls.lib.avs_whisper_job272_abi()==272 and cls.lib.avs_whisper340_abi()==34002
    def test_exact_legacy_and_model_pins(self):
        self.assertEqual(b.COMMIT,'2eeeba56e9edd762b4b38467bab96c2517163158')
        self.assertIn('AvsWhisper.framework/AvsWhisper',(A/'native_library.dart').read_text())
        self.assertIn('whisper_bundle().attach',(A/'build_adapter.py').read_text())
    def test_apk_contract(self):
        # Reuse the previous native tests with Apple package verification instead of APK.
        stage=self.job/'Whisper273/bundle';fw=stage/b.REL;fw.mkdir(parents=True)
        (fw/b.NAME).write_bytes(thin());(fw/'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable':b.NAME,'CFBundleSupportedPlatforms':['iPhoneOS'],'CFBundlePackageType':'FMWK'}));(fw/'LICENSE.txt').write_text('fixture license');(fw/'source.json').write_text(json.dumps({'commit':b.COMMIT,'backend':'cpu+metal','job_abi':272,'gpu_abi':530,'license_sha256':b.sha(fw/'LICENSE.txt')}))
        self.assertEqual(b.verify(stage),fw)
        app=self.job/'AVS.app';app.mkdir();b.attach(SimpleNamespace(work=self.job),app);self.assertEqual(b.verify(app),app/b.REL);self.assertRaises(ValueError,b.attach,SimpleNamespace(work=self.job),app)
        binary=app/b.REL/b.NAME
        for invalid in (thin(platform=7),thin(minimum=0x110000),thin(kind=2)):
            binary.write_bytes(invalid);self.assertRaises(ValueError,b.verify,app)
        binary.write_bytes(thin());(app/b.REL/'LICENSE.txt').write_text('modified');self.assertRaises(ValueError,b.verify,app)
        self.assertRaises(ValueError,b.verify,self.job/'missing')
if __name__=='__main__':unittest.main(verbosity=2)
