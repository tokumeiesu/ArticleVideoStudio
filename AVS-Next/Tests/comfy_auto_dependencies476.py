"""Offline index fixture, real wheel acquisition/metadata validation. No model inference."""
import base64,hashlib,io,json,os,struct,subprocess,sys,sysconfig,tempfile,unittest,wave,zipfile
from pathlib import Path
from unittest.mock import patch
from comfy_extensions475 import ext,desktop,nt,torch,MODULE,CODE,fixture,make_wheel,NAME,SOURCE,request

class Index:
    def __init__(self,root):self.root=root;self.index={};self.requests=[];self.files={}
    def add(self,name,version,depends=(),tag='py3-none-any',python='>=3.11',yanked=False,code='raise AssertionError("metadata must not import")'):
        fn=f'{name}-{version}-{tag}.whl';meta=f'{name}-{version}.dist-info/';buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:
            z.writestr(meta+'METADATA',f'Name: {name}\nVersion: {version}\nRequires-Python: {python}\n'+''.join(f'Requires-Dist: {d}\n' for d in depends));z.writestr(meta+'WHEEL',f'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: {tag}\n');z.writestr(meta+'RECORD','');z.writestr(name+'/__init__.py',code)
        data=buf.getvalue();url='https://files.pythonhosted.org/packages/fixture/'+fn;self.files[url]=data
        f=dict(filename=fn,url=url,size=len(data),digests={'sha256':hashlib.sha256(data).hexdigest()},packagetype='bdist_wheel',yanked=yanked,requires_python=python)
        self.index.setdefault(name,{})[version]=dict(info=dict(name=name,version=version,requires_dist=list(depends),requires_python=python),urls=[f]);return f
    def release(self,n,v=None):
        self.requests.append((n,v));rows=self.index[n]
        if v is None:return dict(info=next(iter(rows.values()))['info'],releases={k:r['urls'] for k,r in rows.items()})
        return rows[v]
class Response(io.BytesIO):
    status=200
    def __init__(self,data):super().__init__(data);self.headers={'Content-Length':str(len(data))}
class Auto(unittest.TestCase):
    def test_backtrack_abi_and_base(self):
        with tempfile.TemporaryDirectory() as tmp:
            ix=Index(Path(tmp));ix.add('avsnode476','1.0',('avsdep476>=1','avsother476==1.0'));ix.add('avsdep476','4.0',tag='cp39-cp39-win_amd64');ix.add('avsdep476','3.0',('torch>=999',));ix.add('avsdep476','2.0',('avsleaf476>=2',));ix.add('avsdep476','1.0',('avsleaf476<2',));ix.add('avsother476','1.0',('avsleaf476<2',));ix.add('avsleaf476','2.0');ix.add('avsleaf476','1.0');ix.add('avsleaf476','1.5',python='>=99');ix.add('avsleaf476','1.4',yanked=True)
            lock=ext.auto_plan476(['avsnode476==1.0'],[],ix.release,{'torch':torch.__version__});self.assertEqual({d['name']:d['version'] for d in lock['extensions475']['packages']},{'avsdep476':'1.0','avsleaf476':'1.0','avsother476':'1.0'});self.assertEqual(len(ix.requests),len(set(ix.requests)))
            self.assertEqual(ext.auto_requirements476('avsnode476==1.0\r\n[extensions-auto]\r\n# optional\r\n'),(['avsnode476==1.0'],[]))
            self.assertEqual(ext.auto_requirements476('avsnode476==1.0\n[extensions-auto]'),(['avsnode476==1.0'],[]))
    def test_actual_acquire_verify_and_tamper(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);ix=Index(base);ix.add('avsnode476','1.0',('avsdep476>=1',));ix.add('avsdep476','1.0',('avsleaf476==1.0',));ix.add('avsleaf476','1.0');desc={'packages':[{'name':'torch','version':torch.__version__}]};q={'descriptor':desc}
            with patch.object(nt,'record',return_value=desc),patch.object(desktop,'release',side_effect=ix.release),patch.object(ext,'response',side_effect=lambda url:Response(ix.files[url])),patch.object(desktop,'fetch',side_effect=lambda url,limit:ix.files[url]):
                plan=desktop.torch_custom(dict(q,op='torch_wheels_plan',requirements='avsnode476==1.0\n[extensions-auto]\navsdep476<2'),base);self.assertFalse(plan['executed']);lock=plan['lock'];self.assertEqual(len(lock['extensions475']['packages']),2)
                result=desktop.torch_custom(dict(q,op='torch_wheels_acquire',lock=lock),base);self.assertTrue(result['validated']);self.assertFalse(result['executed']);self.assertEqual(desktop.torch_custom(dict(q,op='torch_wheels_verify'),base)['lock'],lock)
                d=lock['extensions475']['packages'][0];path=next(base.rglob(d['sha256']+'.whl'));path.write_bytes(b'bad')
                with self.assertRaisesRegex(ValueError,'altered extension'):desktop.torch_custom(dict(q,op='torch_wheels_verify'),base)
    @unittest.skipUnless(sys.platform=='linux' and Path(sysconfig.get_path('include'),'Python.h').exists(),'host C compiler headers required')
    def test_auto_native_audio_execution(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);ix=Index(base);src=base/'test.c';src.write_text(SOURCE);binary=base/(NAME+sysconfig.get_config_var('EXT_SUFFIX'))
            subprocess.run(['cc','-shared','-fPIC','-I'+sysconfig.get_path('include'),str(src),'-o',str(binary)],check=True,capture_output=True)
            native=make_wheel(base/'source',binary=binary)['packages'][0]
            f=dict(filename=native['filename'],url=native['url'],size=native['size'],digests={'sha256':native['sha256']},packagetype='bdist_wheel',yanked=False)
            ix.index[NAME]={'1.0':dict(info=dict(name=NAME,version='1.0'),urls=[f])};ix.files[f['url']]=(base/'source'/(native['sha256']+'.whl')).read_bytes()
            ix.add(MODULE,'1.0',(NAME+'>=1',),code=CODE.replace('import torch','import torch\nimport '+NAME).replace('w=torch.ones((1,channels,frames),dtype=torch.float32)*.5','w=torch.ones((1,channels,frames),dtype=torch.float32)*'+NAME+'.scale()'))
            desc={'packages':[{'name':'torch','version':torch.__version__}]};q={'descriptor':desc};old=Path.cwd();os.chdir(base)
            try:
                with patch.object(nt,'record',return_value=desc),patch.object(nt,'execute',side_effect=lambda *a,custom=None,**kw:custom(torch)) as run,patch.object(desktop,'release',side_effect=ix.release),patch.object(ext,'response',side_effect=lambda url:Response(ix.files[url])),patch.object(desktop,'fetch',side_effect=lambda url,limit:ix.files[url]):
                    plan=desktop.torch_custom(dict(q,op='torch_wheels_plan',requirements=MODULE+'==1.0\n[extensions-auto]'),base);lock=plan['lock'];self.assertEqual(lock['extensions475']['packages'],[native]);self.assertTrue(desktop.torch_custom(dict(q,op='torch_wheels_acquire',lock=lock),base)['validated']);run.assert_not_called();self.assertNotIn(NAME,sys.modules)
                    graph=dict(request(),descriptor=desc,op='torch_custom_plan');self.assertFalse(desktop.torch_custom(graph,base)['executed']);run.assert_not_called()
                    result=desktop.torch_custom(dict(graph,op='torch_custom_execute',approved=True,lock=lock),base);self.assertTrue(result['audio_executed470']);self.assertTrue(str(sys.modules[NAME].__file__).startswith(str(base/'avs-extension475')))
                    with wave.open(io.BytesIO(base64.b64decode(result['outputs'][0]['wav']))) as w:self.assertEqual(w.readframes(1),struct.pack('<hh',4096,-8192))
            finally:sys.modules.pop(NAME,None);os.chdir(old)
    def test_fixed_bundle_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);ix=Index(base);ix.add('avsnode476','1.0',('filelock>=3',));desc={'packages':[{'name':'torch','version':torch.__version__},{'name':'filelock','version':'3.29.0'}]};q={'descriptor':desc}
            with patch.object(nt,'record',return_value=desc),patch.object(desktop,'release',side_effect=ix.release),patch.object(desktop,'fetch',side_effect=lambda url,limit:ix.files[url]):
                lock=desktop.torch_custom(dict(q,op='torch_wheels_plan',requirements='avsnode476==1.0\n[extensions-auto]'),base)['lock'];self.assertNotIn('extensions475',lock);self.assertTrue(desktop.torch_custom(dict(q,op='torch_wheels_acquire',lock=lock),base)['validated']);self.assertEqual(desktop.torch_custom(dict(q,op='torch_wheels_verify'),base)['lock'],lock)
    def test_reject_unresolvable(self):
        with tempfile.TemporaryDirectory() as tmp:
            for dep in ('torch>=999','torchaudio==1','avsdep476[extra]','avsdep476 @ https://example.org/x','avsdep476>=2'):
                ix=Index(Path(tmp));ix.add('avsnode476','1.0',(dep,));ix.add('avsdep476','1.0')
                with self.subTest(dep=dep),self.assertRaises(ValueError):ext.auto_plan476(['avsnode476'],[],ix.release,{'torch':torch.__version__})
            ix=Index(Path(tmp));ix.add('avsnode476','1.0',('avsdep476',));ix.add('avsdep476','1.0',('avsnode476',))
            with self.assertRaises(ValueError):ext.auto_plan476(['avsnode476'],[],ix.release,{'torch':torch.__version__})
if __name__=='__main__':unittest.main(verbosity=2)
