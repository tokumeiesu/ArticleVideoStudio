from pathlib import Path
import struct,tempfile,runpy,unittest
root=Path(__file__).resolve().parents[1]
mod=runpy.run_path(str(root/'Flutter/assets/environment/runtime_install.py'))
stage=mod['stage_windows_cuda798']
def pe(path,names=(),arch=0x8664,delay=()):
 b=bytearray(4096);b[:2]=b'MZ';at=0x80;opt=at+24
 struct.pack_into('<I',b,0x3c,at)
 b[at:at+4]=b'PE\0\0'
 struct.pack_into('<HH',b,at+4,arch,1)
 struct.pack_into('<H',b,at+20,240)
 struct.pack_into('<H',b,opt,0x20b);struct.pack_into('<I',b,opt+108,16)
 struct.pack_into('<III',b,opt+240+12,0x1000,0xd00,0x200)
 for idx,off,stride,name_at,first,items in ((1,0x200,20,12,0x400,names),(13,0x300,32,4,0x600,delay)):
  if items:struct.pack_into('<II',b,opt+112+idx*8,off+0xe00,(len(items)+1)*stride)
  for i,n in enumerate(items):
   if idx==13:struct.pack_into('<I',b,off+stride*i,1)
   loc=first+i*64
   struct.pack_into('<I',b,off+stride*i+name_at,loc+0xe00);b[loc:loc+len(n)]=n.encode()
 path.parent.mkdir(exist_ok=True,parents=True);path.write_bytes(b)
class Test(unittest.TestCase):
 def test_cuda12_cuda13_and_dependency_closure(self):
  for major,sub in [(12,'bin'),(13,'bin/x64')]:
   with tempfile.TemporaryDirectory() as t:
    root=Path(t);sdk=root/'sdk';exe=root/'stage'/'test.exe'
    blas=f'cublas64_{major}.dll';lt=f'cublaslt64_{major}.dll';runtime=f'cudart64_{major}.dll'
    pe(exe,[blas,'nvcuda.dll',runtime]);pe(sdk/sub/blas,delay=[lt]);pe(sdk/sub/lt);pe(sdk/sub/runtime)
    pe(sdk/'bin/arm64'/blas,arch=0xaa64)
    self.assertEqual(stage(exe,sdk),sorted({blas,lt,runtime}))
    self.assertFalse((exe.parent/'nvcuda.dll').exists())
 def test_missing_and_wrong_arch(self):
  with tempfile.TemporaryDirectory() as t:
   root=Path(t);sdk=root/'sdk';exe=root/'stage'/'test.exe'
   name='cublas64_13.dll'
   pe(exe,[name]);pe(sdk/'bin/cublas64_12.dll')
   with self.assertRaisesRegex(ValueError,'missing the linked x64 DLL'):stage(exe,sdk)
   pe(sdk/'bin/x64'/name,arch=0xaa64)
   with self.assertRaisesRegex(ValueError,'not Windows x64'):stage(exe,sdk)
 def test_exact_previous_worker_continues_but_tampering_fails(self):
  for kind,tag in [('whisper','531'),('llama','538')]:
   with tempfile.TemporaryDirectory() as t:
    root=Path(t);worker=runpy.run_path(str(Path(mod['__file__']).parent/f'{kind}_desktop{tag}.py'))
    target,identity,name=worker['profile'](root,'win-x64','cuda')
    verify=worker['verify']; code=verify.__code__
    # Read the exact fallback literal; do not give an arbitrary unsigned folder
    # to the resolver. The older receipt is recreated with sealed fixture bytes.
    import re
    prior=next(x for x in code.co_consts if isinstance(x,str) and re.fullmatch('[0-9a-f]{64}',x))
    old=worker['COMMIT']+f'-{tag}-cuda-'+prior
    (root/'safe').mkdir();exe=root/'safe'/name;exe.write_bytes(b'known executable fixture')
    mod['publish'](exe.parent,root/old,old,exe)
    opts={'language':'ja'} if kind=='whisper' else {}
    self.assertEqual(verify(root,'win-x64','cuda',**opts),root/old/name)
    (root/old/name).write_bytes(b'different')
    with self.assertRaises(ValueError):verify(root,'win-x64','cuda',**opts)

if __name__=='__main__':unittest.main()


