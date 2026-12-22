"""Fixture-backed GitHub acquisition and shared dependency/launch checks."""
import io, stat, tempfile, unittest, zipfile, importlib.util
from pathlib import Path
from unittest.mock import patch
import comfy_registry485 as m
A='a'*40;B='b'*40;REPO='owner/demo'
def archive(sha=A,extra=(),root=None):
    buf=io.BytesIO();wrapper=root or 'Demo-'+sha
    with zipfile.ZipFile(buf,'w') as z:
        z.writestr(wrapper+'/','');z.writestr(wrapper+'/__init__.py','NODE_CLASS_MAPPINGS={"Fixture":object}');z.writestr(wrapper+'/requirements.txt','leaf>=1\n')
        for n,data in extra:z.writestr(n,data)
    return buf.getvalue()
class GithubTests(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.base=Path(t.name);self.sha=A;self.payload=archive()
        self.calls=[]
        def api(path):
            self.calls.append(path)
            if path=='/repos/owner/demo':return {'private':False,'full_name':'Owner/Demo','default_branch':'main'}
            return {'sha':self.sha}
        for k,fn in [('github_json488',api),('fetch',lambda u,h,l,o:o.write(self.payload))]:
            p=patch.object(m,k,side_effect=fn);p.start();self.addCleanup(p.stop)
    def test_identity_and_plan(self):
        p=m.github_plan488('https://github.com/Owner/Demo.git');self.assertEqual(p['repo'],REPO);self.assertEqual(p['version'],A);self.assertTrue(p['track_default']);self.assertEqual(self.calls,['/repos/owner/demo','/repos/owner/demo/commits/main']);self.assertFalse(m.github_plan488(REPO,A)['track_default'])
        for v in ['https://evil.com/owner/demo','https://github.com/owner/demo?x=1','../demo','owner/demo/tree/main','owner/%2e%2e','owner/demo#x']:
            with self.assertRaises(ValueError):m.github_repo488(v)
        with self.assertRaises(ValueError):m.github_plan488(REPO,B)
    def test_approval_and_pinned_archive(self):
        req={'op':'comfy_registry_github_stage488','repo':REPO,'commit':A,'track_default':True}
        with self.assertRaises(ValueError):m.dispatch(self.base,self.base,req)
        r=m.dispatch(self.base,self.base,dict(req,approved=True));self.assertFalse(r['executed']);self.assertEqual(r['requirements'],['leaf>=1']);self.assertEqual(r['github'],{'repo':REPO,'track_default':True});self.assertEqual(m.fetch.call_args.args[:2],('https://codeload.github.com/owner/demo/zip/'+A,'codeload.github.com'));self.assertTrue(m.github_stage488(self.base,REPO,A,True)['reused'])
    def test_refresh_and_failure(self):
        a=m.github_stage488(self.base,REPO,A,True);self.sha=B;self.payload=b'bad';self.assertEqual(len(m.refresh(self.base)['errors']),1);self.assertEqual(m.candidates(self.base)[0]['version'],A);self.payload=archive(B);self.assertEqual(m.refresh(self.base)['nodes'][0]['version'],B);pack=self.base/'comfy-registry485'/('node-'+a['id']);self.assertTrue((pack/(A+'-'+a['sha256'])).is_dir())
    def test_pin_not_refreshed(self):
        m.github_stage488(self.base,REPO,A);self.sha=B;self.assertEqual(m.refresh(self.base)['nodes'][0]['version'],A);self.assertEqual(self.calls,[])
        with self.assertRaises(ValueError):m.github_stage488(self.base,REPO,A,True)
    def test_unsafe_archive(self):
        for payload in [archive(root='other-'+A),archive(extra=[('Demo-'+A+'/../bad','x')]),archive(extra=[('Demo-'+A+'/__INIT__.py','x')]),archive(extra=[('Demo-'+A+'/.gitmodules','x')])]:
            self.payload=payload
            with self.assertRaises(ValueError):m.github_stage488(self.base,REPO,A)
        z=zipfile.ZipInfo('Demo-'+A+'/link');z.create_system=3;z.external_attr=(stat.S_IFLNK|0o777)<<16;self.payload=archive(extra=[(z,'../x')]);self.assertRaises(ValueError,m.github_stage488,self.base,REPO,A);self.assertEqual(m.candidates(self.base),[])
    def test_tamper_and_reserved_id(self):
        r=m.github_stage488(self.base,REPO,A);p=self.base/'comfy-registry485'/('node-'+r['id'])/(A+'-'+r['sha256'])/'tree/__init__.py';p.write_text('changed');self.assertRaises(ValueError,m.candidates,self.base);self.assertRaises(ValueError,m.stage,self.base,r['id'])
    def test_workflow_hint_and_dependency_dispatch(self):
        g={'nodes':[{'type':'Foo','properties':{'aux_id':'Owner/Demo','ver':A}}]};p=m.workflow_plan487(self.base,g);self.assertEqual(p['github_hints'],[{'type':'Foo','repo':REPO,'commit':A}]);self.assertEqual(p['packs'],[])
        with patch.object(m,'dependency_plan',return_value={'packages':3}) as dep:
            r=m.dispatch(self.base,self.base,{'op':'comfy_registry_github_stage488','repo':REPO,'commit':A,'approved':True,'prepare_dependencies':True});self.assertEqual(r['dependency'],{'packages':3});self.assertEqual(dep.call_args.args[2]['op'],'comfy_registry_dependencies485')
    def test_shared_dependency_and_execution_snapshot(self):
        spec=importlib.util.spec_from_file_location('githubfixture',Path(__file__).with_name('comfy_registry_launch486.py'));fixture=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixture)
        f=fixture.LaunchTests();f.setUp();self.addCleanup(f.doCleanups)
        # Fixture patches fetch, so replace only the repository download for this test.
        with patch.object(m,'fetch',side_effect=lambda u,h,l,o:o.write(archive())):node=m.github_stage488(f.base,REPO,A)
        r=m.dependency_plan(f.root,f.base,dict(f.f.req,op='comfy_registry_dependencies485'));req=dict(f.f.req,approved=True,registry_approved486=True,registry_nodes486=r['nodes'],dependency_id=r['dependency_id']);sites,runtime,names=m.launch_combined(f.root,f.base,req,f.scratch());self.assertEqual(names,[node['id']]);self.assertTrue((runtime/'custom_nodes'/names[0]/'__init__.py').is_file());self.assertTrue((sites[1]/'leaf/__init__.py').is_file())
if __name__=='__main__':unittest.main()
