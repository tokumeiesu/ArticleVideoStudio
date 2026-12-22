"""iOS diffusion framework and policy regression. SDK-free, no real SD inference."""
import ctypes, hashlib, json, os, pathlib, plistlib, runpy, shutil, struct, subprocess, sys, tempfile, threading, unittest, zipfile
from types import SimpleNamespace
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Adapters/iOS';sys.path.insert(0,str(A));import diffusion_build290 as D

def macho(platform=2,cpu=0x100000c,kind=6,minimum=0x100000,deps=('/System/Library/Frameworks/Metal.framework/Metal','/usr/lib/libSystem.B.dylib')):
    cmds=[struct.pack('<6I',0x32,24,platform,minimum,0x1a0000,0)]
    for dep in deps:
        data=dep.encode()+b'\0';size=(24+len(data)+7)//8*8;cmds.append(struct.pack('<6I',0xc,size,24,0,0,0)+data.ljust(size-24,b'\0'))
    payload=b''.join(cmds);return struct.pack('<8I',0xfeedfacf,cpu,0,kind,len(cmds),len(payload),0,0)+payload

def stage(root,data=None):
    fw=root/D.REL;fw.mkdir(parents=True);b=fw/D.NAME;b.write_bytes(macho() if data is None else data)
    (fw/'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable':D.NAME,'CFBundleSupportedPlatforms':['iPhoneOS'],'CFBundlePackageType':'FMWK','MinimumOSVersion':'16.0'}))
    z=fw/'LICENSES.zip'
    with zipfile.ZipFile(z,'w') as archive:archive.writestr('LICENSE','fixture license')
    (fw/'source.json').write_text(json.dumps(D.receipt(b,z)));return fw

class IosDiffusion(unittest.TestCase):
 def test_framework(self):
    with tempfile.TemporaryDirectory() as t:
        r=pathlib.Path(t);self.assertEqual(stage(r),D.verify(r))
 def test_macho_rejects_wrong_platform_abi_type_minimum(self):
    for data in (macho(platform=7),macho(cpu=0x1000007),macho(kind=2),macho(minimum=0x110000),macho(deps=('/usr/lib/libSystem.B.dylib',)),macho(deps=('/System/Library/Frameworks/Metal.framework/Metal','@rpath/unbundled.dylib'))):
        with self.subTest(data=data),tempfile.TemporaryDirectory() as t:
            root=pathlib.Path(t);stage(root,data)
            with self.assertRaises(ValueError):D.verify(root)
 def test_receipt_corruption(self):
    for name in (D.NAME,'LICENSES.zip','source.json'):
        with tempfile.TemporaryDirectory() as t:
            r=pathlib.Path(t);fw=stage(r);p=fw/name;p.write_bytes(p.read_bytes()+b'bad')
            with self.assertRaises(ValueError):D.verify(r)
 def test_missing_and_symlink(self):
    with tempfile.TemporaryDirectory() as t:
        r=pathlib.Path(t)
        with self.assertRaises(ValueError):D.verify(r)
        fw=stage(r);p=fw/D.NAME;p.rename(r/'original');p.symlink_to(r/'original')
        with self.assertRaises(ValueError):D.verify(r)
 def test_attach(self):
    with tempfile.TemporaryDirectory() as t:
        r=pathlib.Path(t);source=stage(r/'Diffusion290/bundle');app=r/'app';app.mkdir();ctx=SimpleNamespace(work=r)
        D.attach(ctx,app);self.assertEqual(D.verify(app).joinpath(D.NAME).read_bytes(),source.joinpath(D.NAME).read_bytes())
        with self.assertRaises(ValueError):D.attach(ctx,app)
 def test_prepare_mock(self):
    with tempfile.TemporaryDirectory() as t:
        r=pathlib.Path(t);sdk=r/'sdk';sdk.mkdir();calls=[]
        def run(*args,cwd):
            calls.append(tuple(map(str,args)))
            if 'checkout' in args:(cwd/'include').mkdir();(cwd/'include/stable-diffusion.h').touch();(cwd/'LICENSE').write_text('fixture')
            if '--build' in args:
                out=pathlib.Path(args[args.index('--build')+1]);out.mkdir();(out/D.NAME).write_bytes(macho())
        ctx=SimpleNamespace(work=r,source=ROOT,executable=lambda name:name,run=run)
        answers=[D.COMMIT+'\n','','',str(sdk)+'\n','\n'.join('0000 T _'+s for s in D.SYMBOLS),'@rpath/AvsDiffusion.framework/AvsDiffusion\n']
        with patch.object(D.subprocess,'check_output',side_effect=answers):D.prepare(ctx)
        self.assertTrue(any('-DAVS_APPLE_METAL386=ON' in a and '-DCMAKE_OSX_ARCHITECTURES=arm64' in a for a in calls));D.verify(r/'Diffusion290/bundle')
 def test_source_wiring(self):
    c=(A/'Diffusion290.cmake.txt').read_text();self.assertIn('GGML_METAL_EMBED_LIBRARY',c);self.assertIn('AVS_APPLE_METAL386',c);self.assertIn('AvsDiffusionJob290.cpp',c)
    self.assertEqual(hashlib.sha256((ROOT/'Flutter/assets/environment/diffusion/AvsBackendE11d.h').read_bytes()).hexdigest(),'46a724ffa8274b80fdbf301cb2feebe28afe4b8395434cad316fdf5394771805')
    a=(A/'build_adapter.py').read_text();self.assertTrue(all('diffusion_bundle().'+x in a for x in ('prepare(ctx)','attach(ctx,bundle)','verify(bundle)')))
    s=(ROOT/'Flutter/lib/bundled_diffusion.dart').read_text();self.assertIn("'backend':backend",s);self.assertIn('pending.rename',s);self.assertIn("selection!['backend']",s);self.assertIn('inferenceMemory.runModel',s)
    self.assertIn('AvsDiffusion.framework/AvsDiffusion',(A/'native_library.dart').read_text());self.assertIn("requestedBackend??await bundledDiffusionSelectedBackend()",(ROOT/'Flutter/lib/environment_diffusion.dart').read_text())
 def test_native_policy_cancel_and_no_fallback(self):
    header=runpy.run_path(str(ROOT/'Tests/environment265_reference.py'))['HEADER'];assets=ROOT/'Flutter/assets/environment/diffusion'
    # Require actual requested backend and parameter placement in the mock context.
    header=header.replace('p->model_path&&*p->model_path?','p->model_path&&*p->model_path&&p->backend&&p->params_backend&&std::strcmp(p->backend,p->params_backend)==0&&std::strcmp(p->backend,p->model_path+std::strlen(p->model_path)-(std::strstr(p->model_path,"Metal0")?6:3))==0?')
    for no_metal in (False,True):
      with tempfile.TemporaryDirectory() as t:
        r=pathlib.Path(t);(r/'stable-diffusion.h').write_text(header.replace('Metal0\\tfixture\\n','') if no_metal else header);lib=r/'libtest.so';subprocess.run(['g++','-std=c++17','-shared','-fPIC','-pthread','-I'+str(r),str(assets/'AvsDiffusionE11.cpp'),str(assets/'AvsMediaE11.cpp'),str(ROOT/'Core/native_diffusion/AvsDiffusionJob290.cpp'),'-lz','-o',str(lib)],check=True,timeout=60)
        native=ctypes.CDLL(str(lib));self.assertEqual(native.avs_diffusion_job290_abi(),290);job=native.avs_diffusion_job290;job.argtypes=[ctypes.c_char_p]*6+[ctypes.c_int]*3+[ctypes.c_int64]+[ctypes.c_int]*2+[ctypes.c_float]+[ctypes.c_int]*2+[ctypes.c_char_p,ctypes.c_int];job.restype=ctypes.c_int
        output=r/'out.png';marker=r/'cancel';error=ctypes.create_string_buffer(4096)
        def run(policy,steps=1,graph=1):
            model=r/('Metal0' if policy==b'metal' else 'cpu');model.touch();return job(os.fsencode(model),b'sample',b'',os.fsencode(output),os.fsencode(marker),policy,256,256,steps,42,2,graph,7.,0,0,error,len(error))
        self.assertEqual(run(b'cpu'),1);old=output.read_bytes();self.assertNotEqual(run(b'cpu'),1);self.assertEqual(output.read_bytes(),old);output.unlink();self.assertNotEqual(run(b'auto'),1)
        if no_metal:self.assertNotEqual(run(b'metal'),1);self.assertFalse(output.exists());continue
        self.assertEqual(run(b'metal'),1);self.assertEqual(output.read_bytes()[:8],b'\x89PNG\r\n\x1a\n');output.unlink()
        marker.touch();self.assertNotEqual(run(b'metal'),1);marker.unlink();self.assertFalse(output.exists())
        timer=threading.Timer(.15,marker.touch);timer.start();self.assertNotEqual(run(b'metal',30),1);timer.join();marker.unlink();self.assertFalse(output.exists());self.assertEqual(run(b'metal',1,0),1)
if __name__=='__main__':unittest.main(verbosity=2)
