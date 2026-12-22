"""Host checks for the legacy feature alignment and AIVMX metadata preparation.
The real ORT header/target SDK and actual BERT graph are not available here.
"""
import base64,ctypes as C,hashlib,importlib.util,json,math,os,struct,subprocess,tempfile,unittest,shlex,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
def load(p,n):
    spec=importlib.util.spec_from_file_location(n,p);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
meta=load(ASSETS/'aivmx_metadata278.py','meta278');header=load(ROOT/'Core/native_voice/ort_header278.py','header278')
def varint(x):
    a=bytearray()
    while x>=128:a.append((x&127)|128);x>>=7
    a.append(x);return bytes(a)
def field(n,v):return varint(n*8+2)+varint(len(v))+v
def fixture(*,rate=44100,arch='Style-Bert-VITS2 (JP-Extra)',style=float(.125),duplicate=False):
    h=b"{'descr': '<f4', 'fortran_order': False, 'shape': (1, 256), }\n"
    npy=b'\x93NUMPY\x01\x00'+struct.pack('<H',len(h))+h+struct.pack('<256f',*[style]*256)
    manifest={'manifest_version':'1.0','model_format':'ONNX','model_architecture':arch,'speakers':[{'local_id':0,'supported_languages':['ja']}],'name':'検査音源','license':'fixture only'}
    pairs={'aivm_manifest':json.dumps(manifest,ensure_ascii=False),'aivm_hyper_parameters':json.dumps({'data':{'sampling_rate':rate,'add_blank':True}}),'aivm_style_vectors':base64.b64encode(npy).decode()}
    out=field(7,b'fixture graph not an executable ONNX graph')
    for k,v in pairs.items():out+=field(14,field(1,k.encode())+field(2,v.encode()))
    if duplicate:out+=field(14,field(1,b'aivm_manifest')+field(2,b'{}'))
    return out
class Checks(unittest.TestCase):
 def test_alignment(self):
    with tempfile.TemporaryDirectory() as d:
        so=Path(d)/'align.so';subprocess.run(['cc','-std=c11','-shared','-fPIC','-DAVS_BERT_ALIGN_ONLY',str(ROOT/'Core/native_voice/bert278.c'),'-lm','-o',str(so)],check=True)
        align=C.CDLL(str(so)).avs_aivis_bert278_align;align.argtypes=[C.POINTER(C.c_float),C.c_int,C.POINTER(C.c_int32),C.c_int,C.POINTER(C.c_float),C.c_size_t];align.restype=C.c_int
        raw=(C.c_float*(4*1024))(*[i/4096 for i in range(4096)]);reps=(C.c_int32*4)(1,2,0,3);out=(C.c_float*(6*1024))();self.assertEqual(align(raw,4,reps,6,out,len(out)),0)
        for k in range(1024):self.assertEqual(list(out[k*6:k*6+6]),[raw[t*1024+k] for t in (0,1,1,3,3,3)])
        self.assertNotEqual(align(raw,4,reps,6,out,len(out)-1),0);reps[0]=-1;self.assertNotEqual(align(raw,4,reps,6,out,len(out)),0);reps[0]=1;raw[1]=math.nan;self.assertNotEqual(align(raw,4,reps,6,out,len(out)),0);raw[1]=1001;self.assertNotEqual(align(raw,4,reps,6,out,len(out)),0)
 def test_metadata(self):
    with tempfile.TemporaryDirectory() as d:
        p=Path(d)/'日本語.aivmx';p.write_bytes(fixture());r=meta.inspect_aivmx278(str(p));self.assertEqual(r['name'],'検査音源');self.assertEqual(r['style'],[.125]*256);self.assertEqual(r['sha256'],hashlib.sha256(p.read_bytes()).hexdigest());self.assertTrue(r['metadata_only'])
        for data in [fixture(rate=1),fixture(arch='other'),fixture(style=math.nan),fixture(duplicate=True),fixture()[:-1],b'\x72\xff'*100]:
            p.write_bytes(data)
            with self.assertRaises((ValueError,KeyError,UnicodeError)):meta.inspect_aivmx278(str(p))
 def test_both_cpython_bridges(self):
    with tempfile.TemporaryDirectory() as d:
        t=Path(d);p=t/'model.aivmx';p.write_bytes(fixture());source='\n'.join((ASSETS/n).read_text() for n in ('avs_japanese_frontend343.py','aivmx_metadata278.py','mobile_aivis_frontend.py'));(t/'source.py').write_text(source);(t/'request.json').write_text(json.dumps({'op':'inspect_aivmx','path':str(p)}));(t/'harness.c').write_text('''#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char*,const char*,const char*);extern void avs_python_free(char*);
char*readall(char*p){FILE*f=fopen(p,"rb");if(!f)exit(2);fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char*b=calloc(n+1,1);if(fread(b,1,n,f)!=(size_t)n)exit(3);fclose(f);return b;}
int main(int argc,char**argv){char*s=readall(argv[2]),*r=readall(argv[3]);char*out=avs_python_compile_graph(argv[1],s,r);if(!out)return 4;puts(out);avs_python_free(out);free(s);free(r);return 0;}
''')
        flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));home=subprocess.check_output(['python3-config','--prefix'],text=True).strip();minor=f'{sys.version_info.major}.{sys.version_info.minor}'
        for bridge,defines in [('Core/embedded_python/bridge.c',['-DAVS_PRIVATE_HOME']),('Adapters/iOS/ApplePythonBridge264.c',['-pthread'])]:
            exe=t/Path(bridge).stem;subprocess.run(['cc',*defines,'-DAVS_PY_MINOR="'+minor+'"',str(ROOT/bridge),str(t/'harness.c'),'-o',str(exe),*flags],check=True)
            row=json.loads(subprocess.check_output([str(exe),home,str(t/'source.py'),str(t/'request.json')],text=True));self.assertTrue(row['ok'],row);self.assertEqual(row['recipe'],meta.inspect_aivmx278(str(p)))
 def test_header_blob_contract(self):
    data=b'#define ORT_API_VERSION 17\nOrtGetApiBase\n'+b'x'*60000;blob=hashlib.sha1(b'blob '+str(len(data)).encode()+b'\0'+data).hexdigest();header.check(data,blob)
    with self.assertRaises(ValueError):header.check(data+b'!',blob)
 def test_wiring(self):
    old=(ROOT.parent/'Source/Common/StudioAivisOnnx343.Frontend.cs').read_text();self.assertIn('output[k*count+at]=raw[t*1024+k]',old);self.assertIn('ReadStyleE10d1b',old)
    self.assertEqual((ASSETS/'avs_japanese_frontend343.py').read_bytes(),(ROOT.parent/'Source/Common/avs_japanese_frontend343.py').read_bytes())
    for f in ('Adapters/Android/voice_build275.py','Adapters/iOS/voice_build276.py'):self.assertIn('bert278.c',(ROOT/f).read_text())
    gui=(ROOT/'Flutter/lib/environment_setup.dart').read_text();self.assertIn('setupBundledAivisBertInference(context)',gui);self.assertIn('importBundledAivisModelMetadata(context)',gui)
if __name__=='__main__':unittest.main(verbosity=2)
