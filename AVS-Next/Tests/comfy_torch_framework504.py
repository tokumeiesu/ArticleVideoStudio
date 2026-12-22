"""Synthetic Mach-O load commands, real ZIP staging, injected editor (not Apple linker)."""
import struct, unittest, subprocess
from pathlib import Path
from comfy_torch_ios503 import IOS503, a, ASSETS
import torch_framework504 as r

def image(identity,deps=(),rpaths=(),minimum=0x100000):
    def command(cmd,value,start):
        raw=value.encode()+b'\0';n=(start+len(raw)+7)//8*8
        return struct.pack('<III',cmd,n,start)+b'\0'*(start-12)+raw+b'\0'*(n-start-len(raw))
    cmds=[struct.pack('<6I',0x32,24,2,minimum,0x100000,0),command(0xd,identity,24)]
    cmds.extend(command(0xc,d,24) for d in deps);cmds.extend(command(0x8000001c,p,12) for p in rpaths)
    body=b''.join(cmds);return struct.pack('<8I',0xfeedfacf,0x100000c,0,6,len(cmds),len(body),0,0)+body

def editor(path,args):
    h=r.header(path);identity=h['identity'];deps=h['dependencies'];paths=h['rpaths'];i=0
    while i<len(args):
        op,old=args[i:i+2];i+=2
        if op=='-id':identity=old
        elif op=='-change':
            new=args[i];i+=1;deps=[new if d==old else d for d in deps]
        elif op=='-delete_rpath':paths.remove(old)
        elif op=='-add_rpath':paths.append(old)
        else:raise AssertionError(op)
    path.write_bytes(image(identity,deps,paths))

class Framework504(IOS503):
    # Inherit fixtures and old regression tests, but give new native fixtures real identities.
    def fixture(self,dep='@loader_path/lib/libtorch_cpu.dylib',extra=(),cpu_dep='@rpath/libc10.dylib'):
        import zipfile
        self.wheel(extra=[('torch/lib/libtorch_cpu.dylib',image('@rpath/libtorch_cpu.dylib',[cpu_dep],['@loader_path'])),('torch/lib/libc10.dylib',image('@rpath/libc10.dylib',['/usr/lib/libSystem.B.dylib'])),*extra]);p=next(iter(self.paths.values()))
        with zipfile.ZipFile(p) as z:entries={i.filename:z.read(i) for i in z.infolist()}
        entries['torch/_C.cpython-315-ios.so']=image('@rpath/_C.so',[dep],['@loader_path/lib'])
        with zipfile.ZipFile(p,'w') as z:
            for k,v in entries.items():z.writestr(k,v)
        w=self.db['torch']['2.5']['urls'][0];w['size']=p.stat().st_size;w['digests']['sha256']=a.legacy.digest(p)
    def stage_new(self,edit=editor):
        return a.stage_closure(self.stage,self.plan(),self.cache,ASSETS,acquire=self.acquire,symbol_check=lambda *_:None,edit=edit)
    def test_support_chain(self):
        self.fixture();report=self.stage_new();self.assertEqual(len(report['relocated_frameworks']),3)
        base=self.stage/'Frameworks';self.assertEqual(r.header(base/'torch._C.framework/torch._C')['dependencies'],['@rpath/avs-torch-libtorch-cpu.framework/avs-torch-libtorch-cpu']);self.assertEqual(r.header(base/'avs-torch-libtorch-cpu.framework/avs-torch-libtorch-cpu')['dependencies'],['@rpath/avs-torch-libc10.framework/avs-torch-libc10']);self.assertFalse(list(self.std.rglob('*.dylib')));self.assertEqual(len(list(self.std.rglob('*.fwork'))),1);self.assertFalse(report['signed'])
    def test_rpath_chain(self):
        self.fixture(dep='@rpath/libtorch_cpu.dylib');self.assertEqual(len(self.stage_new()['relocated_frameworks']),3)
    def test_missing(self):
        self.fixture(cpu_dep='@rpath/libmissing.dylib');self.assertRaisesRegex(ValueError,'unresolved',self.stage_new);self.assertFalse((self.std/'torch').exists())
    def test_absolute(self):
        self.fixture(cpu_dep='/tmp/libc10.dylib');self.assertRaisesRegex(ValueError,'unresolved',self.stage_new)
    def test_noop(self):
        self.fixture();self.assertRaisesRegex(ValueError,'rewrite verification',self.stage_new,lambda *_:None);self.assertFalse((self.std/'torch').exists())
    def test_tool_failure(self):
        self.fixture()
        def fail(*_):raise subprocess.CalledProcessError(1,'install_name_tool')
        self.assertRaises(subprocess.CalledProcessError,self.stage_new,fail);self.assertFalse((self.std/'torch').exists())
    def test_duplicate_id(self):
        self.fixture(extra=[('torch/lib/libduplicate.dylib',image('@rpath/libc10.dylib'))]);self.assertRaisesRegex(ValueError,'duplicate original',self.stage_new)
    def test_name_collision(self):
        self.fixture(extra=[('torch/lib/libtorch-cpu.dylib',image('@rpath/libother.dylib'))]);self.assertRaisesRegex(ValueError,'collision',self.stage_new)
    def test_unsupported_location(self):
        self.fixture(extra=[('torch/other/libother.dylib',image('@rpath/libother.dylib'))]);self.assertRaisesRegex(ValueError,'unsupported',self.stage_new)
    def test_newer_minimum(self):
        self.fixture(extra=[('torch/lib/libfuture.dylib',image('@rpath/libfuture.dylib',minimum=0x110000))]);self.assertRaisesRegex(ValueError,'newer',self.stage_new)

# Do not run imported base suite twice when discovered by unittest.
del IOS503
if __name__=='__main__':unittest.main(verbosity=2)
