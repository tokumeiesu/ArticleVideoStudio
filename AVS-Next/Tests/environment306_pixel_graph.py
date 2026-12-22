"""Selected-image DAG host execution, with actual isolated CPython and both C bridges.
No target Flutter build or device claims.
"""
import base64,copy,json,random,shlex,shutil,struct,subprocess,sys,tempfile,unittest,zlib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];A=ROOT/'Flutter/assets/embedded_python'
sys.path.insert(0,str(A));sys.path.insert(0,str(A/'Packaging-E11c-25.0.zip'))
from avs_graph_e11c4c import builtin_pixel_dag,mixed_solid,pixel_dag_probe
from mobile_builtin import dispatch as mobile
from dependency_setup import execution

def node(t,**p):return dict(class_type=t,inputs=p)
def request(w=2,h=1,a=None,b=None):
    if a is None:a=bytes.fromhex('0000ffff8000')
    if b is None:b=bytes.fromhex('ff00000040ff')
    g={'a':node('AVSLoadImage'),'b':node('AVSLoadImage'),'mix':node('AVSBlendSolidImages',a=['a',0],b=['b',0],weight=25),'inv':node('ImageInvert',image=['mix',0]),'sa':node('SaveImage',images=['mix',0],filename_prefix='合成'),'sb':node('SaveImage',images=['inv',0],filename_prefix='反転')}
    return dict(op='pixel_graph',workflow=g,images={'a':dict(width=w,height=h,rgb_hex=a.hex()),'b':dict(width=w,height=h,rgb_hex=b.hex())})
def pixels(o):
    d=base64.b64decode(o['png'],validate=True);assert d[:8]==b'\x89PNG\r\n\x1a\n';pos=8;chunks=[];end=False
    while pos<len(d):
        n,k=struct.unpack_from('>I4s',d,pos);p=d[pos+8:pos+8+n];assert len(p)==n and struct.unpack_from('>I',d,pos+8+n)[0]==zlib.crc32(k+p)&0xffffffff;pos+=12+n
        if k==b'IHDR':assert struct.unpack('>IIBBBBB',p)==(o['width'],o['height'],8,2,0,0,0)
        if k==b'IDAT':chunks.append(p)
        if k==b'IEND':end=True
    assert end and pos==len(d);raw=zlib.decompress(b''.join(chunks));stride=3*o['width']+1;assert len(raw)==stride*o['height']
    assert all(raw[i]==0 for i in range(0,len(raw),stride));return b''.join(raw[i+1:i+stride] for i in range(0,len(raw),stride))
def big_request():
    r=random.Random(306);a=r.randbytes(256*256*3);b=r.randbytes(len(a));q=request(256,256,a,b)
    q['workflow']['sc']=node('SaveImage',images=['a',0],filename_prefix='Original A');q['workflow']['sd']=node('SaveImage',images=['b',0],filename_prefix='Original B');return q
def assert_legacy_graph_except_custom(test):
    # Next450 changes only execute_custom within the legacy prefix; all other
    # original helpers remain byte-identical. Actual legacy custom execution is
    # checked separately in comfy_custom_mixed450.py.
    old=(ROOT.parent/'Source/Common/avs_graph_e11c4c.py').read_bytes()
    new=(A/'avs_graph_e11c4c.py').read_bytes()
    test.assertEqual(new.split(b'def execute_custom(',1)[0],old.split(b'def execute_custom(',1)[0])
    test.assertTrue(new[new.index(b'def _cached('):].startswith(old[old.index(b'def _cached('):]))

class PixelTests(unittest.TestCase):
    def test_legacy_prefix(self):
        assert_legacy_graph_except_custom(self)
    def test_probe_and_pixels(self):
        q,expected=pixel_dag_probe();o=execution(q,None)['outputs'][0];self.assertEqual(o['png'],expected);self.assertEqual(pixels(o),bytes.fromhex('ffff00007fff'))
        q=request();o=execution(q,None)['outputs'];expected=bytes.fromhex('4000bfbf7040');self.assertEqual(pixels(o[0]),expected);self.assertEqual(pixels(o[1]),bytes(255-x for x in expected));self.assertEqual(json.loads(mobile(json.dumps(q)))['recipe']['outputs'],o)
    def test_rounding_matches_legacy(self):
        q=request();a=bytes.fromhex(q['images']['a']['rgb_hex']);b=bytes.fromhex(q['images']['b']['rgb_hex'])
        for weight in range(101):
            q['workflow']['mix']['inputs']['weight']=weight
            want=b''.join(mixed_solid(dict(op='mixed_solid',mode='blend',width=1,height=1,a=int.from_bytes(a[i:i+3],'big'),b=int.from_bytes(b[i:i+3],'big'),weight=weight))['outputs'][0]['rgb'].to_bytes(3,'big') for i in range(0,len(a),3))
            self.assertEqual(pixels(execution(q,None)['outputs'][0]),want)
    def test_four_full_size_outputs(self):
        q=big_request();a=bytes.fromhex(q['images']['a']['rgb_hex']);b=bytes.fromhex(q['images']['b']['rgb_hex']);o=execution(q,None)['outputs'];self.assertEqual(len(o),4)
        m=bytes((x*75+y*25+50)//100 for x,y in zip(a,b));self.assertEqual([pixels(x) for x in o],[m,bytes(255-x for x in m),a,b]);self.assertTrue(100000<len(mobile(json.dumps(q)).encode())<2097152)
        self.assertEqual(o,execution(dict(q,workflow=dict(reversed(list(q['workflow'].items())))),None)['outputs'])
    def test_reject_bad_inputs(self):
        for mode in ('path','missing','extra','oversize','bool','short','hex','dimensions','weight','wrong_port','cycle','orphan','unsafe_label','custom','extra_field'):
            q=request();g=q['workflow'];i=q['images']
            if mode=='path':g['a']['inputs']['path']='/etc/passwd'
            elif mode=='missing':i.pop('b')
            elif mode=='extra':i['c']=i['a']
            elif mode=='oversize':i['a']['width']=257
            elif mode=='bool':i['a']['width']=True
            elif mode=='short':i['a']['rgb_hex']='abcd'
            elif mode=='hex':i['a']['rgb_hex']='x'*12
            elif mode=='dimensions':i['b'].update(width=1,height=2)
            elif mode=='weight':g['mix']['inputs']['weight']=True
            elif mode=='wrong_port':g['mix']['inputs']['a']=['a',1]
            elif mode=='cycle':g['mix']['inputs']['a']=['inv',0]
            elif mode=='orphan':g['orphan']=node('EmptyImage',width=1,height=1,batch_size=1,color=0)
            elif mode=='unsafe_label':g['sa']['inputs']['filename_prefix']='../escape'
            elif mode=='custom':g['inv']['class_type']='AVSPythonCustomImage'
            elif mode=='extra_field':q['approved']=True
            with self.subTest(mode=mode):
                self.assertFalse(json.loads(mobile(json.dumps(q)))['ok'])
                with self.assertRaises(ValueError):execution(q,None)
    def test_solid_source_with_selected(self):
        q=request();q['workflow']['b']=node('EmptyImage',width=2,height=1,batch_size=1,color=0x123456);q['images'].pop('b');o=execution(q,None)['outputs'][0];a=bytes.fromhex(q['images']['a']['rgb_hex']);self.assertEqual(pixels(o),bytes((x*75+y*25+50)//100 for x,y in zip(a,b'\x12\x34\x56'*2)))
    def test_source_wiring(self):
        lib=ROOT/'Flutter/lib';g=(lib/'generation_docks.dart').read_text();e=(lib/'embedded_ai_runtime.dart').read_text();self.assertIn('MeshTexture.fromEncoded(await file.readAsBytes(),dimensionLimit:inputEdge450)',g);self.assertIn("request={'op':'pixel_graph','workflow':graph,'images':images}",g);self.assertIn('verifyBundledPixelGraph()',e);self.assertIn('inferenceMemory.run(const MemoryNeed',e)
        self.assertIn('5242880',(lib/'environment_embedded_python.dart').read_text());self.assertEqual((A/'bridge.c').read_bytes(),(ROOT/'Core/embedded_python/bridge.c').read_bytes())
    @unittest.skipUnless(shutil.which('cc') and shutil.which('python3-config'),'C embedding SDK required')
    def test_private_host_and_both_bridges(self):
        with tempfile.TemporaryDirectory(prefix='avs306-') as td:
            t=Path(td);a=t/'assets';shutil.copytree(A,a);shutil.copyfile(ROOT/'Flutter/assets/ai_runtime/workflow.py',a/'workflow.py')
            subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),str(t/'private'),shutil.which('cc'),str(a)],check=True,timeout=90)
            home=t/'private/installed';minor=json.loads((home/'receipt.json').read_text())['minor'];q=big_request();raw=json.dumps(q);expected=execution(q,None)['outputs']
            reply=json.loads(subprocess.check_output([str(home/'avs-python-host'),str(home),'execution'],input=raw,text=True,timeout=30));self.assertEqual(reply['outputs'],expected)
            # Exercise the exact Windows entry script with isolated private stdlib
            # on this host; not a native Windows binary test.
            std=home/'lib'/('python'+minor);paths=[str(std),str(std/'lib-dynload')]
            boot='import sys; sys.path[:]= '+repr(paths)+'; import runpy; sys.argv=sys.argv[1:]; runpy.run_path(sys.argv[0],run_name="__main__")'
            result=subprocess.check_output([sys.executable,'-I','-S','-B','-c',boot,str(A/'windows_host.py'),'execution'],input=raw,text=True,timeout=30)
            self.assertEqual(json.loads(result)['outputs'],expected)
            harness=t/'harness.c';harness.write_text(r'''
#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char*,const char*,const char*);
extern void avs_python_free(char*);
static char *load(const char*p){FILE*f=fopen(p,"rb");if(!f)exit(3);fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char*b=malloc(n+1);if(!b||fread(b,1,n,f)!=(size_t)n)exit(3);b[n]=0;fclose(f);return b;}
int main(int argc,char**argv){char*s=load(argv[2]);for(int i=3;i<argc;i++){char*r=load(argv[i]);char*out=avs_python_compile_graph(argv[1],s,r);free(r);if(!out)return 4;puts(out);avs_python_free(out);}free(s);return 0;}
''')
            f=t/'request.json';f.write_text(raw);small=t/'small.json';small.write_text(json.dumps(pixel_dag_probe()[0]));flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True))
            for bridge,defines in [('Core/embedded_python/bridge.c',['-DAVS_PRIVATE_HOME']),('Adapters/iOS/ApplePythonBridge264.c',['-pthread'])]:
                exe=t/Path(bridge).stem;subprocess.run(['cc',*defines,'-DAVS_PY_MINOR="'+minor+'"',str(ROOT/bridge),str(harness),'-o',str(exe),*flags],check=True)
                replies=[json.loads(line) for line in subprocess.check_output([str(exe),str(home),str(A/'mobile_builtin.py'),str(f),str(small)],text=True,timeout=30).splitlines()];self.assertEqual(replies[0]['recipe']['outputs'],expected);self.assertEqual(pixels(replies[1]['recipe']['outputs'][0]),bytes.fromhex('ffff00007fff'))
if __name__=='__main__':unittest.main(verbosity=2)
