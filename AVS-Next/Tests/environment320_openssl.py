"""Pinned source packaging and ARM64 fixture validation. NOT actual OpenSSL build."""
import io, pathlib, shutil, subprocess, sys, tarfile, tempfile, unittest, runpy, os
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'Tools'))
import android_openutau313 as a
import mobile_openutau315 as route
import openutau_cache316 as cache
b=a.prior.load('ssl320_test',a.prior.ANDROID/'Build-OpenSsl320.py')
class Source(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.root=pathlib.Path(t.name)
    def archive(self,rows):
        f=self.root/'archive.tar.gz'
        with tarfile.open(f,'w:gz') as t:
            for name,kind,body in rows:
                m=tarfile.TarInfo(name);m.type=kind
                if kind==tarfile.REGTYPE:m.size=len(body);t.addfile(m,io.BytesIO(body))
                else:m.linkname='outside';t.addfile(m)
        return f
    def test_pin_and_safe_extraction(self):
        self.assertEqual(b.VERSION,'3.5.10');self.assertEqual(b.SHA,'809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03')
        p=b.extract(self.archive([(b.PREFIX+'/Configure',tarfile.REGTYPE,b'fixture')]),self.root/'unpack');self.assertEqual((p/'Configure').read_bytes(),b'fixture')
    def test_bad_archive_entries(self):
        for i,rows in enumerate([
            [('../bad',tarfile.REGTYPE,b'x')],[(b.PREFIX+'/../bad',tarfile.REGTYPE,b'x')],[(b.PREFIX+'/link',tarfile.SYMTYPE,b'')],[(b.PREFIX+'/link',tarfile.LNKTYPE,b'')],[(b.PREFIX+'/x',tarfile.REGTYPE,b'x'),(b.PREFIX+'/X',tarfile.REGTYPE,b'x')],[(b.PREFIX+'\\x',tarfile.REGTYPE,b'x')]]):
            with self.assertRaises(ValueError):b.extract(self.archive(rows),self.root/f'unpack{i}')
    def test_build_uses_pinned_download_ndk_and_flags(self):
        archive=self.archive([(b.PREFIX+'/Configure',tarfile.REGTYPE,b'fixture'),(b.PREFIX+'/LICENSE.txt',tarfile.REGTYPE,b'fixture license')]);stage=self.root/'stage';stage.mkdir();work=self.root/'native'/'work';tool=self.root/'ndk/bin/llvm-readelf';calls=[]
        def download(path,url,digest):self.assertEqual(url,b.URL);self.assertEqual(digest,b.SHA);return archive
        def run(args,**kw):
            calls.append((args,kw));self.assertEqual(kw['env']['ANDROID_NDK_ROOT'],str(self.root/'ndk'));self.assertTrue(kw['env']['PATH'].startswith(str(tool.parent)+os.pathsep))
            if 'build_libs' in args:
                for n in b.LIBS:(kw['cwd']/n).write_bytes(b'fixture binary')
        with patch.object(b.shutil,'which',side_effect=lambda n:n),patch.object(b.subprocess,'run',side_effect=run),patch.dict(os.environ,{'CC':'host-cc','LDFLAGS':'host-flags'}):b.build(self.root/'ndk',tool,work,stage,download)
        self.assertIn('android-arm64',calls[0][0]);self.assertIn('-D__ANDROID_API__=29',calls[0][0]);self.assertIn('-Wl,-z,max-page-size=16384',calls[0][0]);self.assertNotIn('CC',calls[0][1]['env']);self.assertNotIn('LDFLAGS',calls[0][1]['env']);self.assertEqual({p.name for p in stage.iterdir()},{*b.LIBS,b.NOTICE})
    def test_build_failure_no_outputs(self):
        archive=self.archive([(b.PREFIX+'/Configure',tarfile.REGTYPE,b'fixture')]);stage=self.root/'stage';stage.mkdir()
        with patch.object(b.shutil,'which',side_effect=lambda n:n),patch.object(b.subprocess,'run',side_effect=subprocess.CalledProcessError(1,'Configure')):
            with self.assertRaises(subprocess.CalledProcessError):b.build(self.root/'ndk',self.root/'ndk/bin/readelf',self.root/'native'/'work',stage,lambda *a:archive)
        self.assertFalse(list(stage.iterdir()));self.assertTrue((self.root/'openutau320-openssl.log').is_file())
    def test_source_and_cache_wiring(self):
        self.assertIn('Adapters/Android/BuildSupport/Build-OpenSsl320.py',cache.source_files());self.assertTrue({*b.LIBS,b.NOTICE}<=cache.expected('android'))
        s=(ROOT/'Tools/android_openutau313.py').read_text();self.assertLess(s.index('compile_entry('),s.index('ssl_builder.build('));self.assertLess(s.index('ssl_builder.build('),s.index("dotnet,'publish'"));self.assertLess(s.index('ssl_builder.build('),s.index('(stage/RECEIPT).write_text'))
        d=(ROOT/'Adapters/Android/native_library.dart').read_text();self.assertLess(d.index("DynamicLibrary.open('libcrypto.so')"),d.index("DynamicLibrary.open('libavs_openutau.so')"));self.assertIn('0x305000a0',d)
        s=(a.prior.ANDROID/'MobileCoreE10d2g/AvsMobileJob311.cs').read_text();self.assertLess(s.index('SHA256.HashData'),s.index('AvsMobileCoreHostE10d2g.ListAsync(root,ct)',s.index('SHA256.HashData')))
@unittest.skipUnless(all(shutil.which(n) for n in ('clang','ld.lld','readelf')),'cross linker missing')
class Elf(unittest.TestCase):
    def setUp(self):
        self.f=runpy.run_path(str(ROOT/'Tests/environment313_android_openutau.py'))['ActualELF']('test_actual_arm64_elf_and_receipt');self.f.setUp();self.addCleanup(self.f.doCleanups)
    def test_both_libraries_required_and_hash_checked(self):
        self.assertEqual(len(a.verify(self.f.stage,self.f.tool)['files']),7)
        for n in b.LIBS:
            p=self.f.stage/n;old=p.read_bytes();p.unlink()
            with self.assertRaises((ValueError,OSError)):a.verify(self.f.stage,self.f.tool)
            p.write_bytes(old)
    def test_ssl_dependency_required(self):
        p=self.f.root/a.SSL;self.f.compile(p,'int SSL_CTX_new(void){return 1;} int TLS_method(void){return 1;}')
        with self.assertRaisesRegex(ValueError,'native dependencies'):a.inspect(self.f.tool,p,a.SSL)
    def test_wrong_ssl_export_rejected(self):
        p=self.f.root/a.SSL;self.f.compile(p,'extern int EVP_sha256(void); int other(void){return EVP_sha256();}',self.f.stage/a.CRYPTO)
        with self.assertRaisesRegex(ValueError,'native exports'):a.inspect(self.f.tool,p,a.SSL)
    def test_apk_crypto_tamper_rejected(self):
        app,g=self.f.runner();a.attach(self.f.stage,app,self.f.tool)
        with self.f.apk(app) as z:self.assertFalse(a.verify_apk(z,self.f.stage,self.f.tool)['runtimeVerified'])
        for n in b.LIBS:
            with self.f.apk(app,replace={'lib/arm64-v8a/'+n:b'bad'}) as z:
                with self.assertRaises(ValueError):a.verify_apk(z,self.f.stage,self.f.tool)
    def test_collision_rejected(self):
        app,g=self.f.runner();p=app/'android/app/src/main/jniLibs/arm64-v8a'/a.CRYPTO;p.parent.mkdir(parents=True);p.write_bytes(b'existing')
        with self.assertRaisesRegex(ValueError,'collision'):a.attach(self.f.stage,app,self.f.tool)
        self.assertEqual(p.read_bytes(),b'existing')
if __name__=='__main__':unittest.main(verbosity=2)
