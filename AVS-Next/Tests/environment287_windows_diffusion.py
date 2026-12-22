"""Windows profile, archive and isolated publication tests. No Windows DLL execution on Linux."""
import hashlib, io, json, os, pathlib, runpy, struct, tarfile, tempfile, threading, unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
D=runpy.run_path(str(ROOT/'Flutter/assets/environment/diffusion_job.py'))
G=D['install'].__globals__
M=G['M']

def pe(machine=0x8664,characteristics=0x2000,magic=0x20b):
    b=bytearray(256);b[:2]=b'MZ';struct.pack_into('<I',b,60,128);b[128:132]=b'PE\0\0';struct.pack_into('<H',b,132,machine);struct.pack_into('<H',b,150,characteristics);struct.pack_into('<H',b,152,magic);return bytes(b)

class WindowsDiffusion(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=pathlib.Path(self.tmp.name);self.stop=threading.Event()
    def test_profiles(self):
        self.assertEqual(D['library_name']('win-x64'),'avs_diffusion.dll');self.assertEqual(D['profile_revision']('win-x64','cpu'),D['WINDOWS_REVISION'])
        for rid,backend in [('win-x64','metal'),('win-arm64','cpu'),('android-arm64','cpu')]:
            with self.assertRaises(ValueError):D['profile_revision'](rid,backend)
        self.assertEqual(D['profile_revision']('linux-x64','cpu'),D['RUNTIME_REVISION'])
    def test_windows_configuration(self):
        args=D['configure_args']('cmake',self.root/'source',self.root/'build','win-x64','cpu',zlib=self.root/'zlib')
        self.assertIn('Visual Studio 17 2022',args);self.assertIn('x64',args);self.assertIn('-DAVS_ZLIB_SOURCE='+str(self.root/'zlib'),args);self.assertFalse(any('CMAKE_C_COMPILER' in str(a) for a in args))
        with self.assertRaises(ValueError):D['configure_args']('cmake','src','build','win-x64','cpu')
    def test_unix_config_unchanged(self):
        for rid,backend in [('linux-x64','vulkan'),('osx-arm64','metal'),('linux-arm64','cpu')]:
            args=D['configure_args']('cmake','src','build',rid,backend,'/usr/bin/cc','/usr/bin/c++');self.assertIn('-DCMAKE_C_COMPILER=/usr/bin/cc',args);self.assertNotIn('-G',args)
    def test_pe_validation(self):
        f=self.root/'runtime.dll';f.write_bytes(pe());D['validate_pe'](f)
        for raw in (b'ELF',pe(0xaa64),pe(characteristics=0),pe(magic=0x10b),pe()[:145]):
            f.write_bytes(raw)
            with self.assertRaises(ValueError):D['validate_pe'](f)
    def test_probe_isolated(self):
        f=self.root/'runtime.dll';f.write_bytes(pe())
        with patch.dict(G,{'run':unittest.mock.Mock(),'load':unittest.mock.Mock(side_effect=AssertionError('parent must not load DLL'))}):
            D['probe_staged'](f,'win-x64','cpu',self.stop);args=G['run'].call_args.args[0];self.assertEqual(args[-3:],['--probe',f,'cpu'])
    def test_cancelled_probe(self):
        f=self.root/'runtime.dll';f.write_bytes(pe())
        def cancel(*a):self.stop.set()
        with patch.dict(G,{'run':cancel}):
            with self.assertRaises(RuntimeError):D['probe_staged'](f,'win-x64','cpu',self.stop)
    def test_zlib_fixed_archive(self):
        work=self.root/'work';work.mkdir()
        def fetch(url,sha,archive,stop):
            self.assertEqual(url,D['ZLIB_URL']);self.assertEqual(sha,D['ZLIB_SHA']);self.assertIs(stop,self.stop)
            with tarfile.open(archive,'w:gz') as t:
                for n in ('zlib.h','zconf.h'):
                    e=tarfile.TarInfo('zlib-1.3.1/'+n);e.size=3;t.addfile(e,io.BytesIO(b'abc'))
        with patch.dict(M,{'fetch':fetch}):
            source=D['windows_zlib'](self.root,work,self.stop);self.assertEqual((source/'zlib.h').read_bytes(),b'abc')
    def test_publish_only_after_probe(self):
        for passes in (False,True):
            root=self.root/str(passes);target=root/D['WINDOWS_REVISION'];events=[]
            def run(args,stop,timeout,env=None,capture=False):
                if 'rev-parse' in args:return D['COMMIT']
                if 'status' in args:return ''
                if '--build' in args:
                    build=pathlib.Path(args[args.index('--build')+1]);build.mkdir();(build/'avs_diffusion.dll').write_bytes(pe())
                if '--probe' in args:
                    self.assertFalse(target.exists());events.append('probe')
                    if not passes:raise RuntimeError('DLL ABI test failed')
                return ''
            with patch.dict(M,{'build_tool':lambda name:name}),patch.dict(G,{'run':run,'windows_zlib':lambda root,work,stop:work/'zlib'}):
                if passes:
                    D['install'](root,'win-x64',self.stop);self.assertEqual(D['runtime'](root,'win-x64').read_bytes(),pe());self.assertEqual(events,['probe'])
                else:
                    with self.assertRaises(RuntimeError):D['install'](root,'win-x64',self.stop)
                    self.assertFalse(target.exists())
    def test_corrupt_cache_repair(self):
        raw=struct.pack('<Q',2)+b'{}'+b'1234567890';m=dict(repo=D['CANDIDATES'][0][0],file=D['CANDIDATES'][0][1],license='creativeml-openrail-m',revision='a'*40,sha=hashlib.sha256(raw).hexdigest(),size=len(raw));p=D['model_path'](self.root,m);p.write_bytes(b'bad')
        with self.assertRaises(ValueError):D['verify_model'](self.root,m)
        class Response(io.BytesIO):
            status=200;headers={'Content-Length':str(len(raw))}
        class Opener:
            def open(self,*a,**k):return Response(raw)
        with patch.object(G['urllib'].request,'build_opener',return_value=Opener()):self.assertEqual(D['acquire'](self.root,m,self.stop).read_bytes(),raw)
        self.assertEqual([f.read_bytes() for f in self.root.glob('*.corrupt-*')],[b'bad'])
    def test_wiring(self):
        dart=(ROOT/'Flutter/lib/environment_diffusion.dart').read_text();adapter=(ROOT/'Adapters/Windows/native_library.dart').read_text();cmake=(ROOT/'Flutter/assets/environment/diffusion/CMakeLists.txt').read_text()
        self.assertIn(D['WINDOWS_REVISION'],dart);self.assertIn("setup['runtime']==revision",dart);self.assertIn('diffusionBuildTools',dart);self.assertIn('vswhere.exe',adapter);self.assertIn('Microsoft.VisualStudio.Workload.VCTools',adapter);self.assertIn('add_library(avs_zlib STATIC',cmake);self.assertIn('elseif(NOT WIN32)',cmake)

if __name__=='__main__':unittest.main(verbosity=2)
