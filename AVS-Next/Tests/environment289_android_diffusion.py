"""Android packaging and ABI regression fixtures. No NDK or GPU inference."""
import io,json,os,pathlib,runpy,struct,subprocess,tempfile,unittest,zipfile,sys,ctypes,threading,time
from unittest.mock import patch
from types import SimpleNamespace
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Adapters/Android';D=runpy.run_path(str(A/'diffusion_build289.py'));G=D['prepare'].__globals__

def elf(align=16384,machine=183,kind=3):
    b=bytearray(128);b[:6]=b'\x7fELF\x02\x01';struct.pack_into('<HH',b,16,kind,machine);struct.pack_into('<Q',b,32,64);struct.pack_into('<HH',b,54,56,1);struct.pack_into('<IIQQQQQQ',b,64,1,5,0,0,0,len(b),len(b),align);return bytes(b)

def license_zip():
    b=io.BytesIO()
    with zipfile.ZipFile(b,'w') as z:z.writestr('LICENSE','test license')
    return b.getvalue()

def receipt(data,licenses):return dict(commit=D['COMMIT'],backend='cpu',abi=11003,graphAbi=1,jobAbi=289,sha256=D['sha'](data),licensesSha256=D['sha'](licenses))

def add_apk(z,data=None,licenses=None,record=None):
    data=elf() if data is None else data;licenses=license_zip() if licenses is None else licenses
    z.writestr('lib/arm64-v8a/'+D['LIB'],data);z.writestr('assets/'+D['LICENSES'],licenses);z.writestr('assets/'+D['RECEIPT'],json.dumps(receipt(data,licenses) if record is None else record))

class AndroidDiffusion(unittest.TestCase):
 def test_elf(self):
    D['validate_elf'](elf())
    for b in (b'bad',elf(4096),elf(32767),elf(machine=62),elf(kind=2),elf()[:100]):
        with self.assertRaises(RuntimeError):D['validate_elf'](b)
 def test_bad_extent(self):
    b=bytearray(elf());struct.pack_into('<Q',b,96,1000)
    with self.assertRaises(RuntimeError):D['validate_elf'](b)
 def test_apk(self):
    with zipfile.ZipFile(io.BytesIO(),'w') as z:add_apk(z);D['verify'](z)
 def test_missing(self):
    with zipfile.ZipFile(io.BytesIO(),'w') as z:
        with self.assertRaises(RuntimeError):D['verify'](z)
 def test_receipt(self):
    for field,value in [('commit','bad'),('sha256','bad'),('backend','vulkan'),('graphAbi',2),('licensesSha256','bad')]:
        record=receipt(elf(),license_zip());record[field]=value
        with zipfile.ZipFile(io.BytesIO(),'w') as z:
            add_apk(z,record=record)
            with self.assertRaises(RuntimeError):D['verify'](z)
 def test_gradle(self):
    for ext in ('kts','groovy'):
        with tempfile.TemporaryDirectory() as t:
            root=pathlib.Path(t);p=root/'android/app'/('build.gradle.kts' if ext=='kts' else 'build.gradle');p.parent.mkdir(parents=True);p.write_text('android {}\n');D['preserve_binary'](root);text=p.read_text();D['preserve_binary'](root);self.assertEqual(text,p.read_text());self.assertIn('keepDebugSymbols',text);self.assertIn(D['LIB'],text)
 def test_prepare_fixture(self):
    with tempfile.TemporaryDirectory() as t:
        root=pathlib.Path(t);work=root/'work';work.mkdir();app=root/'app';gradle=app/'android/app/build.gradle.kts';gradle.parent.mkdir(parents=True);gradle.write_text('android {}');ndk=root/'ndk';tc=ndk/'build/cmake/android.toolchain.cmake';tc.parent.mkdir(parents=True);tc.touch();sdk=root/'sdk';events=[]
        def run(*args,cwd):
            events.append(tuple(map(str,args)))
            if 'checkout' in args:(cwd/'include').mkdir();(cwd/'include/stable-diffusion.h').touch();(cwd/'LICENSE').write_text('license')
            if '--build' in args:out=pathlib.Path(args[args.index('--build')+1]);out.mkdir();(out/D['LIB']).write_bytes(elf())
        ctx=SimpleNamespace(source=ROOT,work=work,app=app,executable=lambda x:x,run=run)
        with patch.dict(os.environ,{'ANDROID_NDK_HOME':str(ndk),'ANDROID_SDK_ROOT':str(sdk)}),patch.object(G['subprocess'],'check_output',side_effect=[D['COMMIT']+'\n','']),patch.object(G['shutil'],'which',side_effect=lambda x:x):D['prepare'](ctx)
        self.assertTrue(any('-DANDROID_ABI=arm64-v8a' in a for a in events));self.assertTrue(any('submodule' in a for a in events));self.assertIn('keepDebugSymbols',gradle.read_text());self.assertEqual((app/'android/app/src/main/jniLibs/arm64-v8a'/D['LIB']).read_bytes(),elf())
 def test_source_wiring(self):
    s=(A/'build_adapter.py').read_text();self.assertIn('diffusion289().prepare(ctx)',s);self.assertIn('diffusion289().verify(z)',s)
    cm=(A/'Diffusion289.cmake.txt').read_text();self.assertIn('max-page-size=16384',cm);self.assertIn('stable-diffusion z android log dl',cm);self.assertIn('SD_VULKAN',cm)
    legacy=ROOT.parent/'Source/Common/NativeGeneration383/AvsBackendE11d.h';self.assertEqual(legacy.read_bytes(),(ROOT/'Flutter/assets/environment/diffusion/AvsBackendE11d.h').read_bytes())
    gui=(ROOT/'Flutter/lib/environment_setup.dart').read_text();self.assertIn('アプリ同梱ARM64 CPU',gui);common=(ROOT/'Flutter/lib/environment_diffusion.dart').read_text();self.assertIn('setupBundledDiffusionRuntime(context,backend:backend)',common);self.assertIn('setupBundledDiffusionModel(context,alias:modelAlias,backend:backend,localModel:localModel,video444:video443)',common);self.assertIn('generateBundledDiffusion(request,_mobileCancel,report)',common);model=(ROOT/'Flutter/lib/bundled_diffusion.dart').read_text();self.assertIn('inferenceMemory.runModel(InferenceWork.image',model);self.assertIn('sha256.bind(file.openRead())',model);self.assertIn('pending.rename',model);self.assertIn('bytes=$offset-',model);self.assertIn('instantiateImageCodec',model);self.assertIn('bundledWorkflowAvailable))...[',(ROOT/'Flutter/lib/generation_docks.dart').read_text())
 def test_native_abi_fixture(self):
    fixture=runpy.run_path(str(ROOT/'Tests/environment265_reference.py'))['HEADER'];assets=ROOT/'Flutter/assets/environment/diffusion'
    with tempfile.TemporaryDirectory() as t:
        root=pathlib.Path(t);(root/'stable-diffusion.h').write_text(fixture);lib=root/'libtest.so';subprocess.run(['g++','-std=c++17','-shared','-fPIC','-pthread','-I'+str(root),str(assets/'AvsDiffusionE11.cpp'),str(assets/'AvsMediaE11.cpp'),str(A/'AvsDiffusionJob289.cpp'),'-lz','-o',str(lib)],check=True,timeout=60);native=ctypes.CDLL(str(lib));self.assertEqual(native.avs_diffusion_e11_abi(),11003);self.assertEqual(native.avs_diffusion_graph_abi(),1);out=ctypes.create_string_buffer(64);self.assertEqual(native.avs_diffusion_e11_backend(b'cpu',out,64),0);self.assertEqual(out.value,b'cpu');self.assertNotEqual(native.avs_diffusion_e11_backend(b'invalid',out,64),0)
        self.assertEqual(native.avs_diffusion_job289_abi(),289)
        job=native.avs_diffusion_job289;job.argtypes=[ctypes.c_char_p]*5+[ctypes.c_int]*3+[ctypes.c_int64]+[ctypes.c_int]*2+[ctypes.c_float]+[ctypes.c_int]*2+[ctypes.c_char_p,ctypes.c_int];job.restype=ctypes.c_int
        model=root/'model';model.touch();output=root/'out.png';marker=root/'cancel';error=ctypes.create_string_buffer(4096)
        def run(steps=2,graph=1):return job(os.fsencode(model),b'sample',b'',os.fsencode(output),os.fsencode(marker),256,256,steps,42,2,graph,7.0,0,0,error,len(error))
        self.assertEqual(run(),1);self.assertEqual(output.read_bytes()[:8],b'\x89PNG\r\n\x1a\n');output.unlink()
        marker.touch();self.assertNotEqual(run(),1);self.assertFalse(output.exists());marker.unlink()
        timer=threading.Timer(.15,marker.touch);timer.start();self.assertNotEqual(run(30),1);timer.join();self.assertFalse(output.exists());marker.unlink()
        self.assertEqual(run(1,0),1);self.assertTrue(output.exists())
if __name__=='__main__':unittest.main(verbosity=2)
