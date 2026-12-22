"""Offline PyPI metadata fixtures, actual wheel verification and torch audio execution.
Extras are checked against wheel metadata, not only the index. No real model inference.
"""
import base64,copy,hashlib,io,os,struct,sys,tempfile,unittest,wave,zipfile
from pathlib import Path
from unittest.mock import patch
from comfy_auto_dependencies476 import Index,Response,ext,desktop,nt,torch,MODULE,CODE,request

class ExtraIndex(Index):
    def add(self,name,version,depends=(),*,extras=(),wheel_extras=None,**kw):
        f=super().add(name,version,depends,**kw);row=self.index[name][version];row['info']['provides_extra']=list(extras)
        data=self.files[f['url']];buf=io.BytesIO()
        with zipfile.ZipFile(io.BytesIO(data)) as z,zipfile.ZipFile(buf,'w') as out:
            for n in z.namelist():
                b=z.read(n)
                if n.endswith('/METADATA'):
                    b+= ''.join('Provides-Extra: '+x+'\n' for x in (extras if wheel_extras is None else wheel_extras)).encode()
                out.writestr(n,b)
        data=buf.getvalue();self.files[f['url']]=data;f['size']=len(data);f['digests']['sha256']=hashlib.sha256(data).hexdigest();return f

class Extras(unittest.TestCase):
    def test_union_late_activation_backtracking_and_markers(self):
        with tempfile.TemporaryDirectory() as tmp:
            ix=ExtraIndex(Path(tmp))
            ix.add('avsroot477','1.0',('avsdep477[alpha]>=1','avsz477==1.0','avsrootleaf477; extra == "root"'),extras=['root'])
            ix.add('avsdep477','2.0',('avsleaf477>=2; extra == "beta"',),extras=['alpha','beta'])
            ix.add('avsdep477','1.0',('avsleaf477<2; extra == "beta"','avsalpha477; extra == "alpha"','avsunwanted477; extra == "unused"','avsunwanted477; extra == "alpha" and python_version < "1"'),extras=['alpha','beta','unused'])
            ix.add('avsz477','1.0',('avsdep477[beta]','avsleaf477<2'))
            ix.add('avsleaf477','1.0');ix.add('avsleaf477','2.0');ix.add('avsalpha477','1.0');ix.add('avsrootleaf477','1.0')
            roots,extra=ext.auto_requirements476('avsroot477[root]==1.0\n[extensions-auto]\n# optional\n')
            lock=ext.auto_plan476(roots,extra,ix.release,{'torch':torch.__version__})
            self.assertEqual(lock['requested_extras477'],{'avsdep477':['alpha','beta'],'avsroot477':['root']})
            self.assertEqual({x['name']:x['version'] for x in lock['extensions475']['packages']},{'avsalpha477':'1.0','avsdep477':'1.0','avsleaf477':'1.0','avsrootleaf477':'1.0','avsz477':'1.0'})
            self.assertNotIn('avsunwanted477',{n for n,v in ix.requests})
            self.assertEqual(len(ix.requests),len(set(ix.requests)))
    def test_acquire_verify_execute_and_tamper(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);ix=ExtraIndex(base)
            # Actual approved graph uses a module available only through the
            # extra's dependency. Its return value controls the PCM samples.
            ix.add(MODULE,'1.0',('avsfeature477[audio]==1.0',),code=CODE.replace('import torch','import torch\nimport avsleaf477').replace('w=torch.ones((1,channels,frames),dtype=torch.float32)*.5','w=torch.ones((1,channels,frames),dtype=torch.float32)*avsleaf477.scale()'))
            ix.add('avsfeature477','1.0',('avsleaf477==1.0; extra == "audio"',),extras=['audio'])
            ix.add('avsleaf477','1.0',code='def scale(): return .25\n')
            desc={'packages':[{'name':'torch','version':torch.__version__}]};q={'descriptor':desc};old=Path.cwd();os.chdir(base)
            try:
                with patch.object(nt,'record',return_value=desc),patch.object(nt,'execute',side_effect=lambda *a,custom=None,**kw:custom(torch)) as run,patch.object(desktop,'release',side_effect=ix.release),patch.object(ext,'response',side_effect=lambda url:Response(ix.files[url])),patch.object(desktop,'fetch',side_effect=lambda url,limit:ix.files[url]):
                    lock=desktop.torch_custom(dict(q,op='torch_wheels_plan',requirements=MODULE+'==1.0\n[extensions-auto]'),base)['lock'];self.assertEqual(lock['requested_extras477'],{'avsfeature477':['audio']})
                    self.assertTrue(desktop.torch_custom(dict(q,op='torch_wheels_acquire',lock=lock),base)['validated']);self.assertEqual(desktop.torch_custom(dict(q,op='torch_wheels_verify'),base)['lock'],lock)
                    graph=dict(request(),descriptor=desc,op='torch_custom_plan');self.assertFalse(desktop.torch_custom(graph,base)['executed']);run.assert_not_called();self.assertNotIn('avsleaf477',sys.modules)
                    for modified in ({k:v for k,v in lock.items() if k!='requested_extras477'},dict(lock,requested_extras477={'avsfeature477':['unknown']})):
                        with self.assertRaises(ValueError):desktop.torch_custom(dict(graph,op='torch_custom_execute',approved=True,lock=modified),base)
                    result=desktop.torch_custom(dict(graph,op='torch_custom_execute',approved=True,lock=lock),base);self.assertTrue(result['audio_executed470'])
                    with wave.open(io.BytesIO(base64.b64decode(result['outputs'][0]['wav']))) as w:self.assertEqual(w.readframes(1),struct.pack('<hh',4096,-8192))
            finally:sys.modules.pop('avsleaf477',None);os.chdir(old)
    def test_actual_metadata_rejects_index_disagreement(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);ix=ExtraIndex(base);ix.add('avsroot477','1.0',('avsfeature477[audio]',));ix.add('avsfeature477','1.0',extras=['audio'],wheel_extras=[])
            desc={'packages':[{'name':'torch','version':torch.__version__}]};q={'descriptor':desc}
            with patch.object(nt,'record',return_value=desc),patch.object(desktop,'release',side_effect=ix.release),patch.object(ext,'response',side_effect=lambda url:Response(ix.files[url])),patch.object(desktop,'fetch',side_effect=lambda url,limit:ix.files[url]):
                lock=desktop.torch_custom(dict(q,op='torch_wheels_plan',requirements='avsroot477\n[extensions-auto]'),base)['lock']
                with self.assertRaisesRegex(ValueError,'undeclared locked extra'):desktop.torch_custom(dict(q,op='torch_wheels_acquire',lock=lock),base)
                self.assertFalse(list(base.rglob('lock.json')))
    def test_root_extra_without_aux_and_fixed_extra_refusal(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);ix=ExtraIndex(base);ix.add('avsroot477','1.0',('torch>=1; extra == "fast"',),extras=['fast'])
            desc={'packages':[{'name':'torch','version':torch.__version__}]};q={'descriptor':desc}
            with patch.object(nt,'record',return_value=desc),patch.object(desktop,'release',side_effect=ix.release),patch.object(desktop,'fetch',side_effect=lambda url,limit:ix.files[url]):
                lock=desktop.torch_custom(dict(q,op='torch_wheels_plan',requirements='avsroot477[fast]\n[extensions-auto]'),base)['lock'];self.assertEqual(lock['requested_extras477'],{'avsroot477':['fast']});self.assertNotIn('extensions475',lock)
                self.assertTrue(desktop.torch_custom(dict(q,op='torch_wheels_acquire',lock=lock),base)['validated'])
                self.assertEqual(desktop.torch_custom(dict(q,op='torch_wheels_verify'),base)['lock'],lock)
                with self.assertRaises(ValueError):ext.auto_plan476(['avsroot477'],['torch[fast]'],ix.release,{'torch':torch.__version__})
    def test_missing_extra_edge_rejected(self):
        metadata={'a':{'requires_python':'unspecified','requires_dist':['b[x]'],'provides_extra':[]}}
        with self.assertRaisesRegex(ValueError,'missing locked extra'):ext.validate477({'a':{'version':'1.0'}},metadata,{'b':'1.0'},{})
        for x in ({'torch':['x']},{'a':['x','x']},{'a':['X']},{'a':[]}):
            with self.assertRaises(ValueError):ext.extras_map477(x,{'a'})
if __name__=='__main__':unittest.main(verbosity=2)
