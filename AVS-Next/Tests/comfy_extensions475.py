"""Real compiled CPython extension + actual PyTorch AUDIO; offline fixture index.
No claim of ACE-Step, CUDA or a complete model environment.
"""
import base64,hashlib,io,json,os,struct,subprocess,sys,sysconfig,tempfile,unittest,wave,zipfile
from pathlib import Path
from unittest.mock import patch
from comfy_audio470 import CODE,request,fixture,MODULE,desktop,torch,nt
import torch_extensions475 as ext
from _avs_packaging_e11c.tags import sys_tags

NAME='avsfixtureext475'
SOURCE='''#include <Python.h>
static PyObject* scale(PyObject* self, PyObject* args){return PyFloat_FromDouble(0.25);}
static PyMethodDef methods[]={{"scale",scale,METH_NOARGS,"scale"},{NULL,NULL,0,NULL}};
static struct PyModuleDef mod={PyModuleDef_HEAD_INIT,"avsfixtureext475",NULL,-1,methods};
PyMODINIT_FUNC PyInit_avsfixtureext475(void){return PyModule_Create(&mod);}
'''

def make_wheel(cache,*,binary=None,extra=None,depends=None,name=NAME):
    tag=next(iter(sys_tags())) if binary else 'py3-none-any';tag=str(tag);filename=f'{name}-1.0-{tag}.whl';meta=f'{name}-1.0.dist-info/'
    buf=io.BytesIO()
    with zipfile.ZipFile(buf,'w',compression=zipfile.ZIP_DEFLATED) as z:
        z.writestr(meta+'METADATA',f'Name: {name}\nVersion: 1.0\n'+(f'Requires-Dist: {depends}\n' if depends else ''))
        z.writestr(meta+'WHEEL',f'Wheel-Version: 1.0\nRoot-Is-Purelib: {str(not binary).lower()}\nTag: {tag}\n');z.writestr(meta+'RECORD','')
        if binary:z.write(binary,binary.name)
        else:z.writestr(name+'/__init__.py','raise AssertionError("planning must not import")')
        if extra:z.writestr(extra,'bad')
    data=buf.getvalue();sha=hashlib.sha256(data).hexdigest();cache.mkdir(parents=True,exist_ok=True);(cache/(sha+'.whl')).write_bytes(data)
    d=dict(name=name,version='1.0',filename=filename,sha256=sha,url='https://files.pythonhosted.org/packages/fixture/'+filename,size=len(data))
    return dict(schema=1,abi=nt.abi(),packages=[d])

class Extensions(unittest.TestCase):
    def test_plan_and_rejections(self):
        with tempfile.TemporaryDirectory() as tmp:
            cache=Path(tmp);lock=make_wheel(cache);d=lock['packages'][0];raw={'info':{'name':NAME,'version':'1.0'},'urls':[dict(filename=d['filename'],url=d['url'],size=d['size'],digests={'sha256':d['sha256']},packagetype='bdist_wheel',yanked=False)]}
            self.assertEqual(ext.plan(NAME+'==1.0',lambda n,v:raw,{}),lock)
            self.assertEqual(ext.inspect(lock,cache,{},set()),({NAME:'1.0'},{NAME}));self.assertNotIn(NAME,sys.modules)
            self.assertEqual(ext.split_requirements('node==1\r\n[extensions]\r\n'+NAME+'==1.0'),('node==1',NAME+'==1.0'))
            for bad in ('torch==2.10','numpy>=1','foo==1.*','foo @ https://example.com/a','foo==1\nfoo==1','foo[x]==1'):
                with self.subTest(bad=bad),self.assertRaises(ValueError):ext.pins(bad)
            for bad in ('../bad','sitecustomize.pth','torch/evil.py','email/evil.py','a.data/scripts/x','AUX/x'):
                with self.subTest(bad=bad),self.assertRaises(ValueError):ext.inspect(make_wheel(cache,extra=bad),cache,{},set())
            with self.assertRaisesRegex(ValueError,'missing locked dependency'):ext.inspect(make_wheel(cache,depends='missing475==1'),cache,{},set())
            with self.assertRaises(ValueError):ext.inspect(lock,cache,{}, {NAME})
            (cache/(d['sha256']+'.whl')).write_bytes(b'bad')
            with self.assertRaises(ValueError):ext.inspect(lock,cache,{},set())
    def test_streaming_acquire_and_cache(self):
        class Response(io.BytesIO):
            status=200
            def __init__(self,data):super().__init__(data);self.headers={'Content-Length':str(len(data))}
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);lock=make_wheel(root/'source');d=lock['packages'][0];data=(root/'source'/(d['sha256']+'.whl')).read_bytes();cache=root/'cache'
            with patch.object(ext,'response',return_value=Response(b'x'*len(data))):
                with self.assertRaisesRegex(ValueError,'hash/size'):ext.acquire(d,cache)
            self.assertFalse(list(cache.iterdir()))
            with patch.object(ext,'response',return_value=Response(data)) as fetch:
                ext.acquire(d,cache);fetch.assert_called_once_with(d['url'])
            with patch.object(ext,'response') as fetch:
                ext.acquire(d,cache);fetch.assert_not_called()
            self.assertEqual(ext.inspect(lock,cache,{},set())[0],{NAME:'1.0'})
    def test_combined_plan_acquire_verify(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);source=base/'source';source.mkdir();pure=fixture(source,CODE);extra=make_wheel(source);d=extra['packages'][0];p=pure['packages'][0];pd=dict(p,url='https://files.pythonhosted.org/packages/fixture/'+p['filename'],size=(source/(p['sha256']+'.whl')).stat().st_size)
            desc={'packages':[{'name':'torch','version':torch.__version__}]};catalog={}
            for item in (d,pd):
                f=dict(filename=item['filename'],url=item['url'],size=item['size'],digests={'sha256':item['sha256']},packagetype='bdist_wheel',yanked=False)
                catalog[item['name']]=dict(info=dict(name=item['name'],version='1.0'),urls=[f],releases={'1.0':[f]})
            class Response(io.BytesIO):
                status=200
                def __init__(self,data):super().__init__(data);self.headers={'Content-Length':str(len(data))}
            with patch.object(nt,'record',return_value=desc),patch.object(desktop,'release',side_effect=lambda n,v=None:catalog[n]),patch.object(ext,'response',side_effect=lambda url:Response((source/(d['sha256']+'.whl')).read_bytes())),patch.object(desktop,'fetch',side_effect=lambda url,limit:(source/(p['sha256']+'.whl')).read_bytes()):
                q={'descriptor':desc};plan=desktop.torch_custom(dict(q,op='torch_wheels_plan',requirements=MODULE+'==1.0\n[extensions]\n'+NAME+'==1.0'),base);self.assertEqual(plan['lock']['extensions475'],extra);self.assertFalse(plan['executed'])
                result=desktop.torch_custom(dict(q,op='torch_wheels_acquire',lock=plan['lock']),base);self.assertTrue(result['validated']);self.assertFalse(result['executed']);self.assertEqual(desktop.torch_custom(dict(q,op='torch_wheels_verify'),base)['lock'],plan['lock']);self.assertNotIn(NAME,sys.modules)
    @unittest.skipUnless(sys.platform=='linux' and Path(sysconfig.get_path('include'),'Python.h').exists(),'host C compiler headers required')
    def test_actual_native_dependency_in_audio_graph(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);src=base/'test.c';src.write_text(SOURCE);binary=base/(NAME+sysconfig.get_config_var('EXT_SUFFIX'))
            subprocess.run(['cc','-shared','-fPIC','-I'+sysconfig.get_path('include'),str(src),'-o',str(binary)],check=True,capture_output=True)
            desc={'packages':[{'name':'torch','version':torch.__version__}]};key=hashlib.sha256(json.dumps(desc,sort_keys=True,separators=(',',':')).encode()).hexdigest();root=base/'torch-wheel-cache-v1'/key;root.mkdir(parents=True)
            extra=make_wheel(root/'extensions475',binary=binary)
            lock=fixture(root,CODE.replace('import torch','import torch\nimport '+NAME).replace('w=torch.ones((1,channels,frames),dtype=torch.float32)*.5','w=torch.ones((1,channels,frames),dtype=torch.float32)*'+NAME+'.scale()'))
            p=lock['packages'][0];old=root/(p['sha256']+'.whl');buf=io.BytesIO()
            with zipfile.ZipFile(old) as z,zipfile.ZipFile(buf,'w') as out:
                for n in z.namelist():out.writestr(n,z.read(n)+(f'Requires-Dist: {NAME}==1.0\n'.encode() if n.endswith('/METADATA') else b''))
            data=buf.getvalue();p['sha256']=hashlib.sha256(data).hexdigest();(root/(p['sha256']+'.whl')).write_bytes(data)
            lock['extensions475']=extra;(root/'lock.json').write_text(json.dumps(lock))
            q=dict(request(),descriptor=desc,op='torch_custom_plan');prev=Path.cwd();os.chdir(base)
            try:
                with patch.object(nt,'record',return_value=desc),patch.object(nt,'execute',side_effect=lambda *a,custom=None,**kw:custom(torch)) as run:
                    plan=desktop.torch_custom(q,base);self.assertEqual(plan['lock'],lock);self.assertFalse(plan['executed']);self.assertNotIn(NAME,sys.modules);run.assert_not_called()
                    with self.assertRaises(ValueError):desktop.torch_custom(dict(q,op='torch_custom_execute',lock={k:v for k,v in lock.items() if k!='extensions475'},approved=True),base)
                    self.assertNotIn(NAME,sys.modules);run.assert_not_called()
                    result=desktop.torch_custom(dict(q,op='torch_custom_execute',lock=lock,approved=True),base)
                    self.assertTrue(result['audio_executed470']);self.assertTrue(str(sys.modules[NAME].__file__).startswith(str(base/'avs-extension475')))
                    with wave.open(io.BytesIO(base64.b64decode(result['outputs'][0]['wav']))) as w:self.assertEqual(w.readframes(1),struct.pack('<hh',4096,-8192))
            finally:sys.modules.pop(NAME,None);os.chdir(prev)
    def test_source_connections(self):
        root=Path(__file__).resolve().parents[1];lib=(root/'Flutter/lib/environment_embedded_python.dart').read_text();inst=(root/'Flutter/assets/embedded_python/install.py').read_text()
        for token in ('torch_extensions475.py','_approvedWheelPackages475','[extensions]'):self.assertIn(token,lib)
        self.assertIn('torch_extensions475.py',inst)
if __name__=='__main__':unittest.main(verbosity=2)
