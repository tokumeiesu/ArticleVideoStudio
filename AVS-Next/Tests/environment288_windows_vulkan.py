"""Windows Vulkan profile and fail-closed installation fixtures (not GPU/MSVC execution)."""
import hashlib, os, pathlib, runpy, tempfile, threading, unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
D=runpy.run_path(str(ROOT/'Flutter/assets/environment/diffusion_job.py'))
G=D['install'].__globals__;M=G['M']
PE=runpy.run_path(str(ROOT/'Tests/environment287_windows_diffusion.py'))['pe']

class WindowsVulkan(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory();self.addCleanup(tmp.cleanup);self.root=pathlib.Path(tmp.name);self.stop=threading.Event()
        self.sdk=self.root/'SDK with spaces'/'1.4.350.0';self.shader=self.sdk/'Bin/glslc.exe'
        for p in (self.shader,self.sdk/'Include/vulkan/vulkan.h',self.sdk/'Lib/vulkan-1.lib'):
            p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b'fixture')
    def test_profile_isolated(self):
        self.assertEqual(D['profile_revision']('win-x64','vulkan'),D['WINDOWS_VULKAN_REVISION'])
        self.assertEqual(D['profile_revision']('win-x64','cpu'),D['WINDOWS_REVISION'])
        self.assertNotEqual(D['WINDOWS_VULKAN_REVISION'],D['WINDOWS_REVISION'])
        self.assertNotEqual(D['profile_revision']('linux-x64','cuda'),D['WINDOWS_VULKAN_REVISION'])
        for rid,b in [('linux-arm64','cuda'),('win-x64','metal'),('win-arm64','vulkan'),('android-arm64','vulkan')]:
            with self.assertRaises(ValueError):D['profile_revision'](rid,b)
    def test_sdk_root(self):
        self.assertEqual(D['windows_vulkan_sdk'](str(self.shader)),self.sdk)
        for p in ('glslc.exe',self.sdk/'Bin/other.exe',self.sdk/'glslc.exe'):
            with self.assertRaises(ValueError):D['windows_vulkan_sdk'](p)
    def test_incomplete_sdk(self):
        for p in (self.shader,self.sdk/'Include/vulkan/vulkan.h',self.sdk/'Lib/vulkan-1.lib'):
            p.unlink()
            with self.assertRaises(ValueError):D['windows_vulkan_sdk'](self.shader)
            p.write_bytes(b'fixture')
    def test_configure(self):
        args=D['configure_args']('cmake','src','build','win-x64','vulkan',zlib=self.root/'zlib',vulkan_sdk=self.sdk)
        self.assertIn('-DAVS_DIFFUSION_VULKAN=ON',args);self.assertIn('-DAVS_DIFFUSION_METAL=OFF',args);self.assertIn('-DAVS_VULKAN_SDK='+str(self.sdk),args);self.assertIn('x64',args)
        with self.assertRaises(ValueError):D['configure_args']('cmake','src','build','win-x64','vulkan',zlib=self.root/'zlib')
        cpu=D['configure_args']('cmake','src','build','win-x64','cpu',zlib=self.root/'zlib');self.assertIn('-DAVS_DIFFUSION_VULKAN=OFF',cpu);self.assertFalse(any('AVS_VULKAN_SDK' in str(a) for a in cpu))
    def test_sdk_failure_precedes_clone(self):
        root=self.root/'runtime';self.shader.unlink()
        with patch.dict(M,{'build_tool':lambda n:str(self.shader) if n=='glslc' else n}),patch.dict(G,{'run':unittest.mock.Mock()}):
            with self.assertRaises(ValueError):D['install'](root,'win-x64',self.stop,'vulkan')
            G['run'].assert_not_called();self.assertFalse((root/D['WINDOWS_VULKAN_REVISION']).exists())
    def test_gpu_publish_gate_cpu_preservation(self):
        for scenario in ('success','failed-probe','cancelled'):
            root=self.root/scenario;cpu=root/D['WINDOWS_REVISION'];cpu.mkdir(parents=True);marker=cpu/'existing';marker.write_bytes(b'old CPU runtime')
            target=root/D['WINDOWS_VULKAN_REVISION'];events=[]
            def run(args,stop,timeout,env=None,capture=False):
                if 'rev-parse' in args:return D['COMMIT']
                if 'status' in args:return ''
                if args[0]=='cmake' and '-S' in args and '-B' in args:
                    self.assertEqual(env['VULKAN_SDK'],str(self.sdk));self.assertEqual(env['PATH'].split(os.pathsep)[0],str(self.sdk/'Bin'));self.assertIn('-DAVS_VULKAN_SDK='+str(self.sdk),args);events.append('configure')
                if '--build' in args:
                    build=pathlib.Path(args[args.index('--build')+1]);build.mkdir();(build/'avs_diffusion.dll').write_bytes(PE());events.append('build')
                if '--probe' in args:
                    self.assertEqual(args[-1],'vulkan');self.assertFalse(target.exists());events.append('probe')
                    if scenario=='failed-probe':raise RuntimeError('No Vulkan device')
                    if scenario=='cancelled':stop.set()
                return ''
            self.stop.clear()
            with patch.dict(M,{'build_tool':lambda name:str(self.shader) if name=='glslc' else name}),patch.dict(G,{'run':run,'windows_zlib':lambda root,work,stop:work/'zlib'}):
                if scenario=='success':
                    D['install'](root,'win-x64',self.stop,'vulkan');self.assertEqual(D['runtime'](root,'win-x64','vulkan').read_bytes(),PE())
                else:
                    with self.assertRaises(RuntimeError):D['install'](root,'win-x64',self.stop,'vulkan')
                    self.assertFalse(target.exists())
            self.assertEqual(events,['configure','build','probe']);self.assertEqual(marker.read_bytes(),b'old CPU runtime')
    def test_no_silent_cpu_fallback(self):
        class Native:
            def __init__(self,value):self.value=value
            def avs_diffusion_e11_backend(self,policy,out,n):out.value=self.value;return 0
        self.assertEqual(D['select_backend'](Native(b'Vulkan0'),'vulkan'),b'Vulkan0')
        for value in (b'cpu',b'Metal0',b'Vulkan',b'Vulkan-1'):
            with self.assertRaises(ValueError):D['select_backend'](Native(value),'vulkan')
    def test_legacy_reuse_and_wiring(self):
        files=ROOT/'Flutter/assets/environment/diffusion';cmake=(files/'CMakeLists.txt').read_text();dart=(ROOT/'Flutter/lib/environment_diffusion.dart').read_text();tools=(ROOT/'Flutter/lib/environment_build_tools.dart').read_text();adapter=(ROOT/'Adapters/Windows/native_library.dart').read_text()
        self.assertIn(D['WINDOWS_VULKAN_REVISION'],dart);self.assertIn('backend:backend)',dart);self.assertIn('verifyDiffusionShaderCompiler',dart);self.assertIn('await _select(backend,runner.check)',dart);self.assertIn("environmentLlamaRid=='win-x64'?'vulkan':null",adapter);self.assertIn('KhronosGroup.VulkanSDK',adapter);self.assertIn("'--architecture','x64'",adapter);self.assertIn('VULKAN_SDK',adapter);self.assertIn('probe.spv',tools);self.assertIn('bytes[2]!=35',tools)
        for text in ('Vulkan_INCLUDE_DIR','Vulkan_LIBRARY','Vulkan_GLSLC_EXECUTABLE','find_package(Vulkan REQUIRED)','NOT TARGET Vulkan::glslc','NOT TARGET ggml-vulkan','Select exactly one accelerated backend'):
            self.assertIn(text,cmake)
        # The old Foundation backend parser is already carried forward intact.
        self.assertIn('vulkan_name', (files/'AvsBackendE11d.h').read_text())

if __name__=='__main__':unittest.main(verbosity=2)
