"""Workflow-driven Registry acquisition; no real third-party code execution."""
import unittest,tempfile,io,zipfile
from pathlib import Path
from unittest.mock import patch
import comfy_registry485 as m

def node(t,n='',v='',aux=''):
    return {'type':t,'properties':{'cnr_id':n,'ver':v,'aux_id':aux}}

def graph(*nodes):return {'nodes':list(nodes)}

class WorkflowRegistry(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory();self.addCleanup(tmp.cleanup);self.base=Path(tmp.name)
        z=io.BytesIO()
        with zipfile.ZipFile(z,'w') as a:a.writestr('__init__.py','raise RuntimeError("must not execute")')
        self.payload=z.getvalue()
        for name,fn in [('release',lambda n,v=None:dict(id=n,version=v or '2.0.0',url='https://cdn.comfy.org/a/node.zip',requirements=[])),('fetch',lambda u,h,l,o:o.write(self.payload))]:
            p=patch.object(m,name,side_effect=fn);p.start();self.addCleanup(p.stop)
    def plan(self,g):return m.workflow_plan487(self.base,g)
    def test_metadata_dedup_core_and_virtual(self):
        with patch.object(m,'api') as api:
            r=self.plan(graph(node('SaveImage','comfy-core','0.3.4'),node('Note'),node('A','demo','1.0.0'),node('B','demo','1.0.0'),node('A','demo','1.0.0')))
            self.assertEqual(r['core'],['SaveImage']);self.assertEqual(r['packs'][0]['types'],['A','B']);self.assertEqual(r['packs'][0]['versions'],['1.0.0']);self.assertEqual(r['packs'][0]['state'],'missing');api.assert_not_called()
    def test_subgraphs_and_legacy_groups(self):
        g=graph(node('uuid1'));g['definitions']={'subgraphs':[dict(graph(node('uuid2'),node('A','demo','1.0.0')),id='uuid1'),dict(graph(node('uuid1'),node('B','demo','1.0.0')),id='uuid2')]};g['extra']={'groupNodes':{'old':graph(node('C','other','2.0.0'))}}
        with patch.object(m,'api') as api:
            r=self.plan(g);self.assertEqual([x['id'] for x in r['packs']],['demo','other']);self.assertEqual(r['packs'][0]['types'],['A','B']);api.assert_not_called()
    def test_api_name_lookup(self):
        with patch.object(m,'api',return_value={'id':'demo','status':'NodeStatusActive'}) as api:
            r=self.plan({'prompt':{'1':{'class_type':'Foo/Bar','inputs':{'text':'PRIVATE'}},'2':{'class_type':'Foo/Bar','inputs':{}}}})
            api.assert_called_once_with('/comfy-nodes/Foo%2FBar/node');self.assertEqual(r['packs'][0]['versions'],['2.0.0']);self.assertEqual(r['packs'][0]['origins'],['name_lookup'])
    def test_unresolved_and_unsafe(self):
        with patch.object(m,'api',side_effect=RuntimeError('not found')) as api:
            r=self.plan(graph(node('A','../evil','1.0.0'),node('B','demo','nightly'),node('C',aux='owner/repo'),node('D')))
            self.assertEqual(len(r['unresolved']),4);self.assertEqual(r['packs'],[]);api.assert_called_once_with('/comfy-nodes/D/node')
    def test_cached_and_conflict(self):
        m.stage(self.base,'demo','1.0.0');r=self.plan(graph(node('A','demo','1.0.0'),node('B','other','1.0.0'),node('C','other','2.0.0')))
        self.assertEqual([p['state'] for p in r['packs']],['cached','conflict']);self.assertEqual(self.plan(graph(node('A','demo','2.0.0')))['packs'][0]['state'],'conflict')
    def test_batch_stage_exact_and_no_overwrite(self):
        rows=[{'id':'demo','version':'1.0.0'}];req={'op':'comfy_registry_workflow_stage487','packs':rows}
        with self.assertRaises(ValueError):m.dispatch(self.base,self.base,req)
        req['approved']=True;r=m.dispatch(self.base,self.base,req);self.assertEqual(r['acquired'][0]['version'],'1.0.0');self.assertFalse(r['executed']);self.assertEqual(r['errors'],[])
        r=m.dispatch(self.base,self.base,dict(req,packs=[{'id':'demo','version':'2.0.0'},{'id':'other','version':'1.0.0'}]));self.assertEqual(len(r['errors']),1);self.assertEqual(m.candidates(self.base)[0]['version'],'1.0.0');self.assertEqual(r['acquired'][0]['id'],'other')
    def test_dependency_connection(self):
        req={'approved':True,'packs':[{'id':'demo','version':'1.0.0'}],'prepare_dependencies':True}
        with patch.object(m,'dependency_plan',return_value={'packages':4}) as d:
            r=m.workflow_stage487(self.base,self.base,req);self.assertEqual(r['dependency']['packages'],4);self.assertEqual(d.call_args.args[2]['op'],'comfy_registry_dependencies485')
        with patch.object(m,'dependency_plan',side_effect=ValueError('conflict')):
            r=m.workflow_stage487(self.base,self.base,req);self.assertEqual(r['dependency_error'],'conflict');self.assertEqual(len(m.candidates(self.base)),1)
    def test_real_combined_wheel_acquisition(self):
        import importlib.util
        spec=importlib.util.spec_from_file_location('fixture487',Path(__file__).with_name('comfy_dependencies484.py'))
        fixture=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixture)
        f=fixture.DependencyTests();f.setUp();self.addCleanup(f.doCleanups)
        f.add('node-only','1.0')
        with patch.object(m,'release',return_value=dict(id='demo',version='1.0.0',url='https://cdn.comfy.org/a/node.zip',requirements=['node-only==1.0'])):
            r=m.workflow_stage487(f.f.root,f.base,dict(f.req,approved=True,packs=[{'id':'demo','version':'1.0.0'}],prepare_dependencies=True))
        self.assertIsNone(r['dependency_error']);self.assertEqual(r['dependency']['packages'],4);self.assertFalse(r['runtime_ready'])
        self.assertEqual(m.combined_status(f.f.root,f.base,f.req)['dependency_id'],r['dependency']['dependency_id'])
    def test_invalid_batch_preflight(self):
        for rows in ([{'id':'demo','version':'1.0.0'},{'id':'../bad','version':'1.0.0'}],[{'id':'demo','version':'1.0.0'},{'id':'DEMO','version':'1.0.0'}],[{'id':'comfy-core','version':'1.0.0'}]):
            with self.assertRaises(ValueError):m.workflow_stage487(self.base,self.base,{'approved':True,'packs':rows})
        self.assertEqual(m.candidates(self.base),[])
    def test_invalid_graph(self):
        for g in ([],{},graph({'type':[]}),{'nodes':[],'definitions':{'subgraphs':'bad'}},graph(*[node('A')]*4097)):
            with self.assertRaises(ValueError):self.plan(g)

if __name__=='__main__':unittest.main()
