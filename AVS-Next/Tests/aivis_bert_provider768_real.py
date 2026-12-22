"""Real ORT execution fixture, not the trained Aivis model.
Usage: python this.py /path/to/onnxruntime_c_api.h /path/to/libonnxruntime.so
"""
import ctypes as c
from pathlib import Path
import struct, subprocess, sys, tempfile, unittest
ROOT=Path(__file__).resolve().parent.parent
HEADER,RUNTIME=map(Path,sys.argv[1:3])
I64=c.POINTER(c.c_int64); I32=c.POINTER(c.c_int32); F32=c.POINTER(c.c_float)
class Part(c.Structure):
    _fields_=[('ids',I64),('repeats',I32),('n',c.c_int),('phones',c.c_int),
              ('out',F32),('capacity',c.c_size_t),('written',c.c_size_t)]
def vint(v):
    out=bytearray()
    while v>=128:out.append((v&127)|128);v>>=7
    out.append(v);return bytes(out)
def integer(tag,v):return vint(tag<<3)+vint(v)
def data(tag,b):
    if isinstance(b,str):b=b.encode('ascii')
    return vint((tag<<3)|2)+vint(len(b))+b
def value(name,t,dims):
    shape=b''.join(data(1,integer(1,x)) for x in dims)
    return data(1,name)+data(2,data(1,integer(1,t)+data(2,shape)))
def tensor(name,items):
    return integer(1,len(items))+integer(2,7)+data(8,name)+data(9,struct.pack('<'+'q'*len(items),*items))
def node(op,inputs,out,extra=b''):
    return b''.join(data(1,x) for x in inputs)+data(2,out)+data(4,op)+extra
def fixture(path):
    # Minimal ONNX protobuf, opset 13, no external weights or downloads.
    to_float=data(5,data(1,'to')+integer(3,1)+integer(20,2))
    nodes=[node('Add',['input_ids','attention_mask'],'sum'),node('Cast',['sum'],'float',to_float),
           node('Reshape',['float','col'],'reshaped'),node('Expand',['reshaped','target'],'output')]
    graph=(b''.join(data(1,x) for x in nodes)+data(2,'AVS768')+
           data(5,tensor('col',[3,1]))+data(5,tensor('target',[3,1024]))+
           data(11,value('input_ids',7,[1,3]))+data(11,value('attention_mask',7,[1,3]))+
           data(12,value('output',1,[3,1024])))
    path.write_bytes(integer(1,8)+data(7,graph)+data(8,integer(2,13)))
class RealInference(unittest.TestCase):
    def test_cpu_automatic_and_no_silent_npu(self):
        with tempfile.TemporaryDirectory() as tmp:
            model=Path(tmp)/'model.onnx'; fixture(model)
            so=Path(tmp)/'bridge.so'
            subprocess.run(['cc','-std=c11','-O2','-fPIC','-shared',str(ROOT/'Core/native_voice/bert278.c'),
                            '-I'+str(HEADER.parent),'-ldl','-lm','-o',str(so)],check=True)
            lib=c.CDLL(str(so)); run=lib.avs_aivis_bert768_batch
            run.argtypes=[c.c_char_p,c.c_char_p,c.POINTER(Part),c.c_int,c.c_int,I32];run.restype=c.c_int
            old=lib.avs_aivis_bert301_batch;old.argtypes=run.argtypes[:4];old.restype=c.c_int
            ids=(c.c_int64*3)(1,7,2); repeats=(c.c_int32*3)(1,2,1)
            dst=(c.c_float*4096)(*[-99]*4096); parts=(Part*1)(Part(ids,repeats,3,4,dst,4096,99)); used=c.c_int32(9)
            args=[str(RUNTIME.resolve()).encode(),str(model).encode(),parts,1]
            self.assertEqual(run(*args,2,c.byref(used)),-9);self.assertEqual((used.value,parts[0].written),(-1,0))
            self.assertEqual(list(dst),[-99]*4096)
            for policy in (0,1):
                self.assertEqual(run(*args,policy,c.byref(used)),0)
                self.assertEqual((used.value,parts[0].written),(0,4096))
                self.assertEqual(list(dst),[2,8,8,3]*1024)
            self.assertEqual(old(*args),0);self.assertEqual(list(dst),[2,8,8,3]*1024)
            ids[0]=9;self.assertEqual(run(*args,1,c.byref(used)),-1)
            self.assertEqual((used.value,parts[0].written),(-1,0))
if __name__=='__main__':unittest.main(argv=[sys.argv[0]],verbosity=2)