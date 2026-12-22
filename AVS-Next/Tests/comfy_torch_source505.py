"""Local iOS wheel handoff and mock source build; no actual iOS compiler."""
import ctypes, os, tempfile, unittest, shutil, json
from pathlib import Path
from unittest.mock import patch,Mock
from types import SimpleNamespace
from comfy_torch_ios503 import IOS503, ASSETS, a, ROOT
from comfy_torch_framework504 import Framework504, editor
import torch_source505 as s
import ios_torch_load505 as loader

class Source505(IOS503):
    def test_local_closure(self):
        self.wheel(deps=['helper']);self.wheel('helper','1.0','py3-none-any');p=self.paths[next(k for k in self.paths if k.startswith('torch-'))];local=s.inspect_wheel(p,ASSETS,a.legacy.digest(p));plan=a.resolve(ASSETS,self.fetch,local=local)
        self.assertNotIn(('torch',None),self.calls)
        report=a.stage_closure(self.stage,plan,self.cache,ASSETS,local_wheel=p,acquire=self.acquire,symbol_check=lambda *_:None)
        self.assertEqual(len(report['wheels']),2);self.assertFalse(report['signed'])
    def test_unapproved_origin(self):
        self.wheel();p=next(iter(self.paths.values()));plan=a.resolve(ASSETS,self.fetch,local=s.inspect_wheel(p,ASSETS))
        with self.assertRaisesRegex(ValueError,'origin'):a.stage_closure(self.stage,plan,self.cache,ASSETS,acquire=self.acquire)
    def test_changed_local(self):
        self.wheel();p=next(iter(self.paths.values()));local=s.inspect_wheel(p,ASSETS);plan=a.resolve(ASSETS,self.fetch,local=local);p.write_bytes(p.read_bytes()+b'changed')
        with self.assertRaisesRegex(ValueError,'origin|differs'):a.stage_closure(self.stage,plan,self.cache,ASSETS,local_wheel=p,acquire=self.acquire)
        self.assertFalse((self.std/'torch').exists())
    def test_hash_and_platform(self):
        self.wheel(tag='cp315-cp315-macosx_14_0_arm64');p=next(iter(self.paths.values()))
        with self.assertRaisesRegex(ValueError,'hash mismatch'):s.inspect_wheel(p,ASSETS,'0'*64)
        with self.assertRaisesRegex(ValueError,'not iPhoneOS'):s.inspect_wheel(p,ASSETS)
    def test_approval(self):
        self.wheel();p=next(iter(self.paths.values()));digest=a.legacy.digest(p)
        self.assertEqual(s.approved({s.WHEEL_ENV:str(p),s.HASH_ENV:digest}),('',p,digest))
        for bad in ({s.COMMIT_ENV:'main'},{s.WHEEL_ENV:str(p)},{s.WHEEL_ENV:str(p),s.HASH_ENV:digest,s.COMMIT_ENV:'a'*40}):
            with self.assertRaises(ValueError):s.approved(bad)
    def test_host_gate(self):
        with patch.object(s.sys,'platform','linux'):
            with self.assertRaisesRegex(RuntimeError,'native macOS'):s.build('a'*40,self.root)
    def test_source_commands(self):
        calls=[]
        def run(args,**kwargs):
            calls.append(args)
            if 'rev-parse' in args:return SimpleNamespace(stdout='a'*40+'\n')
            if 'status' in args:return SimpleNamespace(stdout=' bbbb deps\n')
            if '--output-dir' in args:shutil.copyfile(p,Path(args[args.index('--output-dir')+1])/p.name)
            return SimpleNamespace(stdout='')
        self.wheel();p=next(iter(self.paths.values()));work=self.root/'build';work.mkdir()
        with patch.object(s.sys,'platform','darwin'),patch.object(s.platform,'machine',return_value='arm64'),patch.object(s.shutil,'which',side_effect=lambda x:x):
            wheel,report=s.build('a'*40,work,runner=run)
        self.assertEqual(wheel.read_bytes(),p.read_bytes());self.assertFalse(report['device_tested']);self.assertTrue(any('--platform' in c and 'ios' in c for c in calls));self.assertEqual(s.build_env({'CIBW_BUILD':'bad','SDKROOT':'bad'})['CIBW_BUILD'],'cp315-ios_arm64_iphoneos')
    def test_source_fallback(self):
        self.wheel();p=next(iter(self.paths.values()));ctx=SimpleNamespace(source=ROOT)
        def resolve(assets,*,local=None):
            if local is None:raise a.Unavailable('missing')
            return aplan(assets,self.fetch,local=local)
        aplan=a.resolve
        with patch.dict(os.environ,{a.MODE:'auto',s.COMMIT_ENV:'a'*40,s.WHEEL_ENV:'',s.HASH_ENV:'','AVS_NEXT_IOS_NATIVE_LOCK496':''}),patch.object(a,'cache_root',return_value=self.cache),patch.object(a,'resolve',side_effect=resolve),patch.object(s,'build',return_value=(p,{'commit':'a'*40,'device_tested':False})),patch.object(a,'stage_closure',wraps=lambda *args,**kw:stage(*args,**kw,acquire=self.acquire,symbol_check=lambda *_:None)):
            result=a.prepare(ctx,self.stage)
        self.assertTrue(result['packaged']);self.assertEqual(result['source_build']['commit'],'a'*40)

stage=a.stage_closure
class Loader505(Framework504):
    def test_exact_mapping(self):
        self.fixture();self.stage_new();paths=loader.mapping(self.std)
        original=str(self.std/'torch/lib/libtorch_cpu.dylib');dest=str(self.stage/'Frameworks/avs-torch-libtorch-cpu.framework/avs-torch-libtorch-cpu')
        self.assertEqual(loader.redirect(original,paths),dest);self.assertEqual(loader.redirect(os.fsencode(original),paths),os.fsencode(dest));self.assertEqual(loader.redirect('libtorch_cpu.dylib',paths),'libtorch_cpu.dylib')
        with patch.object(ctypes.CDLL,'__init__',autospec=True,return_value=None) as init:
            self.assertTrue(loader.install(self.std));ctypes.CDLL(original);self.assertEqual(init.call_args.args[1],dest)
    def test_map_tamper(self):
        self.fixture();self.stage_new();(self.std/loader.MAP).write_text(json.dumps({'torch/lib/libtorch_cpu.dylib':'avs-torch-libc10'}))
        with self.assertRaisesRegex(ValueError,'identity'):loader.mapping(self.std)
    def test_no_map(self):self.assertFalse(loader.install(self.std))

del IOS503, Framework504
if __name__=='__main__':unittest.main(verbosity=2)
