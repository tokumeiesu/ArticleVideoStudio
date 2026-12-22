"""SDK-free Android Vulkan port checks; real host C++ with mock SD API, not GPU inference."""
import ctypes, io, json, os, pathlib, runpy, subprocess, tempfile, threading, unittest, zipfile
from types import SimpleNamespace
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Adapters/Android'
D=runpy.run_path(str(A/'diffusion_build291.py'));G=D['prepare'].__globals__;OLD=runpy.run_path(str(ROOT/'Tests/environment289_android_diffusion.py'))

def add(z,kind='gpu',data=None):
    OLD['add_apk'](z);data=OLD['elf']() if data is None else data
    if kind=='gpu':z.writestr('lib/arm64-v8a/'+D['LIB'],data);r=D['record'](data,z.read('assets/'+D['CPU']['LICENSES']))
    else:r={'status':'not-bundled','reason':'missing-prerequisites'}
    z.writestr('assets/'+D['RECEIPT'],json.dumps(r))

class AndroidVulkan(unittest.TestCase):
 def setUp(self):
    self.env=patch.dict(os.environ,{D['MODE']:'auto'});self.env.start();self.addCleanup(self.env.stop)
 def test_profiles(self):
    for profile in ('auto','cpu','vulkan','bad'):
      with patch.dict(os.environ,{D['MODE']:profile}):
        if profile=='bad':
            with self.assertRaises(RuntimeError):D['mode']()
        else:self.assertEqual(D['mode'](),profile)
 def test_discovery(self):
    with tempfile.TemporaryDirectory() as t:
        r=pathlib.Path(t);ndk=r/'ndk';host=ndk/'toolchains/llvm/prebuilt/linux-x86_64';sdk=r/'sdk';suffix='.exe' if os.name=='nt' else ''
        for f in (host/'bin'/('llvm-nm'+suffix),host/'sysroot/usr/lib/aarch64-linux-android/29/libvulkan.so',sdk/'Include/vulkan/vulkan.hpp',sdk/'Include/vulkan/vulkan.h',sdk/'Bin'/('glslc'+suffix)):
            f.parent.mkdir(parents=True,exist_ok=True);f.touch()
        with patch.dict(os.environ,{'VULKAN_SDK':str(sdk)}):
            tools=D['discover'](ndk);self.assertEqual(tools['loader'].parent.name,'29');self.assertEqual(tools['headers'],sdk/'Include');self.assertEqual(tools['shader'],sdk/'Bin'/('glslc'+suffix));tools['loader'].unlink();self.assertIsNone(D['discover'](ndk))
 def test_configure(self):
    p=pathlib.Path('/test');tools=dict(shader=p/'glslc',loader=p/'29/libvulkan.so',headers=p/'Include',spirv=p/'spirv')
    args=D['configure'](p/'cmake',p/'ninja',p/'tc',p/'src',p/'bridge',p/'work',tools)
    self.assertIn('-DANDROID_PLATFORM=android-29',args);self.assertIn('-DVulkan_LIBRARY=/test/29/libvulkan.so',args);self.assertIn('-DSPIRV-Headers_DIR=/test/spirv',args)
 def test_shader_probe(self):
    with tempfile.TemporaryDirectory() as t:
        root=pathlib.Path(t);tools=dict(nm=root/'nm',loader=root/'libvulkan.so',shader=root/'glslc')
        def run(*args,cwd):
            if '-o' in args:args[-1].write_bytes(b'\x03\x02\x23\x07'+bytes(16))
        ctx=SimpleNamespace(run=run)
        with patch.object(G['subprocess'],'check_output',return_value='000 T vkGetPhysicalDeviceFeatures2\n'):D['shader_probe'](ctx,root,tools)
        with patch.object(G['subprocess'],'check_output',return_value='000 T vkGetPhysicalDeviceFeatures\n'):
            with self.assertRaisesRegex(RuntimeError,'Vulkan 1.1'):D['shader_probe'](ctx,root,tools)
        with patch.object(G['subprocess'],'check_output',return_value='000 T vkGetPhysicalDeviceFeatures2\n'):
            def bad(*args,cwd):
                if '-o' in args:args[-1].write_bytes(b'bad')
            with self.assertRaisesRegex(RuntimeError,'SPIR-V'):D['shader_probe'](SimpleNamespace(run=bad),root,tools)
 def test_apk_profiles(self):
    for kind,profile,ok in [('gpu','auto',True),('gpu','vulkan',True),('gpu','cpu',False),('cpu','auto',True),('cpu','vulkan',False)]:
      with self.subTest(kind=kind,profile=profile),patch.dict(os.environ,{D['MODE']:profile}),zipfile.ZipFile(io.BytesIO(),'w') as z:
        add(z,kind)
        if ok:D['verify'](z)
        else:
            with self.assertRaises(RuntimeError):D['verify'](z)
 def test_apk_corrupt(self):
    with zipfile.ZipFile(io.BytesIO(),'w') as z:
        add(z,data=OLD['elf'](align=4096))
        with self.assertRaises(RuntimeError):D['verify'](z)
    with zipfile.ZipFile(io.BytesIO(),'w') as z:
        add(z,'cpu');z.writestr('lib/arm64-v8a/'+D['LIB'],OLD['elf']())
        with self.assertRaises(RuntimeError):D['verify'](z)
    with zipfile.ZipFile(io.BytesIO(),'w') as z:
        OLD['add_apk'](z)
        with self.assertRaises(RuntimeError):D['verify'](z)
 def test_prepare_missing(self):
    for profile in ('cpu','auto','vulkan'):
      with tempfile.TemporaryDirectory() as t,patch.dict(os.environ,{D['MODE']:profile}),patch.dict(G,{'discover':lambda n:None}):
        r=pathlib.Path(t);assets=r/'android/app/src/main/assets';assets.mkdir(parents=True);ctx=SimpleNamespace(app=r)
        if profile=='vulkan':
            with self.assertRaises(RuntimeError):D['prepare'](ctx)
            self.assertFalse((assets/D['RECEIPT']).exists())
        else:D['prepare'](ctx);self.assertEqual(json.loads((assets/D['RECEIPT']).read_text())['status'],'not-bundled')
 def test_prepare_mock(self):
    with tempfile.TemporaryDirectory() as t:
      r=pathlib.Path(t);app=r/'app';work=r/'work';src=work/'diffusion289/source/include';src.mkdir(parents=True);(src/'stable-diffusion.h').touch();base=app/'android/app';assets=base/'src/main/assets';dst=base/'src/main/jniLibs/arm64-v8a';assets.mkdir(parents=True);dst.mkdir(parents=True);(assets/D['CPU']['LICENSES']).write_bytes(OLD['license_zip']());(base/'build.gradle.kts').write_text('android {}');calls=[]
      tools=dict(nm=r/'nm',shader=r/'glslc',loader=r/'libvulkan.so',headers=r/'include',spirv=None)
      def run(*args,cwd):
        calls.append(tuple(map(str,args)))
        if '-o' in args:args[-1].write_bytes(b'\x03\x02\x23\x07'+bytes(16))
        if '--build' in args:
            out=args[args.index('--build')+1];out.mkdir();(out/D['LIB']).write_bytes(OLD['elf']())
      ctx=SimpleNamespace(work=work,source=ROOT,app=app,run=run)
      syms='\n'.join('000 T '+s for s in ('avs_diffusion_e11_abi','avs_diffusion_graph_abi','avs_diffusion_e11_backend','avs_diffusion_job290_abi','avs_diffusion_job290','avs_diffusion_video444_290'))
      with patch.dict(G,{'discover':lambda n:tools,'cmake_tools':lambda s:(r/'cmake',r/'ninja')}),patch.object(G['subprocess'],'check_output',side_effect=['000 T vkGetPhysicalDeviceFeatures2\n',syms]):D['prepare'](ctx)
      self.assertTrue(any('-DANDROID_PLATFORM=android-29' in a for a in calls));self.assertTrue(any('avs_diffusion_vulkan291' in a for a in calls));self.assertTrue((dst/D['LIB']).exists());self.assertIn(D['LIB'],(base/'build.gradle.kts').read_text())
      self.assertEqual(json.loads((assets/D['RECEIPT']).read_text()),D['record'](OLD['elf'](),(assets/D['CPU']['LICENSES']).read_bytes()))
 def test_wiring(self):
    c=(A/'Diffusion291.cmake.txt').read_text();self.assertIn('set(GGML_VULKAN ON',c);self.assertIn('NOT TARGET ggml-vulkan',c);self.assertIn('max-page-size=16384',c)
    a=(A/'native_library.dart').read_text();self.assertIn("open('libc.so')",a);self.assertIn('if(api<29)',a);self.assertIn(D['LIB'],a)
    for path in [*(ROOT/'Adapters').glob('*/native_library.dart'),ROOT/'Flutter/lib/platform/native_library.dart']:
        self.assertIn('bundledDiffusionJobAbi',path.read_text());self.assertIn("openBundledDiffusion([String backend='cpu'])",path.read_text())
    s=(ROOT/'Flutter/lib/bundled_diffusion_runtime.dart').read_text();self.assertIn('platform.openBundledDiffusion(backend)',s);self.assertIn('vulkan[0-9]+',s)
    self.assertIn('backend!=platform.environmentDiffusionGpuBackend',(ROOT/'Flutter/lib/bundled_diffusion.dart').read_text())
    old=ROOT.parent/'Source/Common/NativeGeneration383/AvsBackendE11d.h';self.assertEqual(old.read_bytes(),(ROOT/'Flutter/assets/environment/diffusion/AvsBackendE11d.h').read_bytes())
 def test_native_policy(self):
    header=runpy.run_path(str(ROOT/'Tests/environment265_reference.py'))['HEADER'];assets=ROOT/'Flutter/assets/environment/diffusion'
    # Mock context rejects mismatching runtime and parameter device; it also rejects CPU fallback for a Vulkan request.
    header=header.replace('p->model_path&&*p->model_path?', 'p->model_path&&*p->model_path&&p->backend&&p->params_backend&&std::strcmp(p->backend,p->params_backend)==0&&std::strcmp(p->backend,p->model_path+std::strlen(p->model_path)-(std::strstr(p->model_path,"Vulkan0")?7:3))==0?')
    for missing in (False,True):
      with tempfile.TemporaryDirectory() as t:
        r=pathlib.Path(t);(r/'stable-diffusion.h').write_text(header.replace('Vulkan0\\tfixture\\n','') if missing else header);lib=r/'libtest.so'
        subprocess.run(['g++','-std=c++17','-shared','-fPIC','-pthread','-I'+str(r),str(assets/'AvsDiffusionE11.cpp'),str(assets/'AvsMediaE11.cpp'),str(ROOT/'Core/native_diffusion/AvsDiffusionJob290.cpp'),'-lz','-o',str(lib)],check=True,timeout=60)
        native=ctypes.CDLL(str(lib));job=native.avs_diffusion_job290;job.argtypes=[ctypes.c_char_p]*6+[ctypes.c_int]*3+[ctypes.c_int64]+[ctypes.c_int]*2+[ctypes.c_float]+[ctypes.c_int]*2+[ctypes.c_char_p,ctypes.c_int];job.restype=ctypes.c_int
        output=r/'out.png';marker=r/'cancel';error=ctypes.create_string_buffer(4096)
        def run(policy,steps=1,graph=1):
            model=r/('Vulkan0' if policy==b'vulkan' else 'cpu');model.touch();return job(os.fsencode(model),b'sample',b'',os.fsencode(output),os.fsencode(marker),policy,256,256,steps,42,2,graph,7.,0,0,error,len(error))
        self.assertEqual(run(b'cpu'),1);output.unlink();self.assertNotEqual(run(b'auto'),1)
        if missing:self.assertNotEqual(run(b'vulkan'),1);self.assertFalse(output.exists());continue
        self.assertEqual(run(b'vulkan'),1);self.assertEqual(output.read_bytes()[:8],b'\x89PNG\r\n\x1a\n');output.unlink()
        timer=threading.Timer(.15,marker.touch);timer.start();self.assertNotEqual(run(b'vulkan',30),1);timer.join();marker.unlink();self.assertFalse(output.exists());self.assertEqual(run(b'vulkan',1,0),1)
if __name__=='__main__':unittest.main(verbosity=2)
