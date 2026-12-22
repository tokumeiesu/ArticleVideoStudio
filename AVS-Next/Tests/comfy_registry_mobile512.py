"""Actual concatenated bundled source, fixture HTTPS responses, real ZIP filesystem."""
import io,json,sys,tempfile,unittest,zipfile,stat,shlex,shutil,subprocess
from pathlib import Path
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
SOURCE='\n'.join((A/n).read_text() for n in ('comfy_source480.py','comfy_registry485.py','comfy_registry_mobile512.py'))
CODE=compile(SOURCE,'bundled-registry512','exec')
SHA='a'*40

def archive(extra=(),wrapper=''):
    f=io.BytesIO()
    with zipfile.ZipFile(f,'w') as z:
        z.writestr(wrapper+'__init__.py','raise RuntimeError("must not execute")')
        z.writestr(wrapper+'requirements.txt','leaf>=1\n')
        z.writestr(wrapper+'install.py','raise RuntimeError("must not execute")')
        for name,data in extra:z.writestr(name,data)
    return f.getvalue()

class MobileRegistry(unittest.TestCase):
    def setUp(self):
        d=tempfile.TemporaryDirectory();self.addCleanup(d.cleanup)
        self.base=Path(d.name).resolve()/'ai-runtime';self.root=self.base/'comfy-upstream-v1';self.root.mkdir(parents=True)
        self.stage=self.base/'.registry512-test';self.stage.mkdir();self.ver='1.0.0';self.payload=archive();self.calls=[]
    def step(self,req,responses=None):
        # The C bridge creates fresh globals on every call. Do the same here.
        ns={};exec(CODE,ns,ns)
        request=dict(req,root=str(self.root),transport_stage=self.stage.name,responses=responses or {})
        return json.loads(ns['dispatch'](json.dumps(request)))
    def fixture(self,url):
        if url.startswith('https://cdn.comfy.org/'):return self.payload
        if url.startswith('https://codeload.github.com/'):return archive(wrapper='demo-'+SHA+'/')
        if url.startswith('https://api.github.com/repos/owner/demo/commits/'):return {'sha':SHA}
        if url=='https://api.github.com/repos/owner/demo':return {'private':False,'full_name':'Owner/Demo','default_branch':'main'}
        if '/nodes/search?' in url:return {'nodes':[{'id':'demo','name':'Demo','latest_version':{'version':self.ver}}],'total':1}
        if '/comfy-nodes/Foo/node' in url:return {'status':'NodeStatusActive','id':'demo'}
        if '/nodes/demo/install' in url:return dict(node_id='demo',version=self.ver,status='NodeVersionStatusActive',deprecated=False,downloadUrl='https://cdn.comfy.org/p/demo/'+self.ver+'/node.zip',dependencies=['extra>=2'])
        raise AssertionError(url)
    def drive(self,op,**args):
        req=dict(op=op,**args);responses={}
        for _ in range(40):
            result=self.step(req,responses)
            if not result['ok']:raise ValueError(result['error'])
            value=result['recipe']
            if value['state']=='done':return value['result']
            url=value['url'];self.assertNotIn(url,responses);self.calls.append(url)
            data=self.fixture(url)
            if isinstance(data,Exception):responses[url]={'error':str(data)};continue
            if isinstance(data,dict):data=json.dumps(data).encode()
            filename='response-'+str(len(responses));(self.stage/filename).write_bytes(data)
            responses[url]={'file':filename,'size':len(data)}
        self.fail('transport never finished')
    def test_search_and_real_stage(self):
        self.assertEqual(self.drive('comfy_registry_search485',query='demo')['nodes'][0]['id'],'demo')
        row=self.drive('comfy_registry_stage485',id='demo',version=self.ver)
        self.assertEqual(row['requirements'],['extra>=2','leaf>=1']);self.assertFalse(row['executed']);self.assertFalse(row['runtime_ready'])
        self.assertEqual(self.drive('comfy_registry_list485')['nodes'][0]['sha256'],row['sha256'])
        self.assertTrue((self.base/'comfy-registry485/node-demo'/(self.ver+'-'+row['sha256'])/'tree/install.py').is_file())
    def test_update_failure_preserves_old(self):
        old=self.drive('comfy_registry_stage485',id='demo');self.ver='2.0.0';self.payload=b'invalid'
        r=self.drive('comfy_registry_refresh485');self.assertEqual(len(r['errors']),1)
        self.assertEqual(self.drive('comfy_registry_list485')['nodes'][0]['sha256'],old['sha256'])
        self.payload=archive([('readme.txt','new')]);self.assertEqual(self.drive('comfy_registry_refresh485')['nodes'][0]['version'],'2.0.0')
        self.assertTrue((self.base/'comfy-registry485/node-demo'/('1.0.0-'+old['sha256'])).is_dir())
    def test_github(self):
        p=self.drive('comfy_registry_github_plan488',repo='https://github.com/Owner/Demo');self.assertEqual(p['version'],SHA)
        with self.assertRaises(ValueError):self.drive('comfy_registry_github_stage488',repo=p['repo'],commit=SHA)
        row=self.drive('comfy_registry_github_stage488',repo=p['repo'],commit=SHA,approved=True,track_default=True)
        self.assertEqual(row['version'],SHA);self.assertFalse(row['executed'])
        self.assertIn('https://codeload.github.com/owner/demo/zip/'+SHA,self.calls)
    def test_workflow_metadata_and_name_lookup(self):
        workflow={'nodes':[{'type':'Foo','properties':{}},{'type':'Bar','properties':{'cnr_id':'demo','ver':self.ver}}]}
        p=self.drive('comfy_registry_workflow_plan487',workflow=workflow)
        self.assertEqual(p['packs'][0]['types'],['Bar','Foo']);self.assertEqual(p['packs'][0]['state'],'missing')
        r=self.drive('comfy_registry_workflow_stage487',approved=True,packs=[{'id':'demo','version':self.ver}]);self.assertEqual(len(r['acquired']),1);self.assertEqual(r['errors'],[])
    def test_traversal(self):
        self.payload=archive([('../escaped','bad')]);self.assertRaises(ValueError,self.drive,'comfy_registry_stage485',id='demo');self.assertFalse((self.base/'escaped').exists());self.assertEqual(self.drive('comfy_registry_list485')['nodes'],[])
    def test_transport_tampering(self):
        req={'op':'comfy_registry_search485','query':'demo'};value=self.step(req)['recipe'];url=value['url'];p=self.stage/'response-0';p.write_bytes(b'{}')
        for row in ({'file':'../outside','size':2},{'file':p.name,'size':1},{'file':p.name,'size':3}):self.assertFalse(self.step(req,{url:row})['ok'])
        p.unlink();outside=self.base/'outside';outside.write_bytes(b'{}');p.symlink_to(outside);self.assertFalse(self.step(req,{url:{'file':p.name,'size':2}})['ok'])
    def test_disallowed_network_and_actions(self):
        old=self.fixture
        self.fixture=lambda url:dict(old(url),downloadUrl='https://evil.example/node.zip')
        self.assertRaises(ValueError,self.drive,'comfy_registry_stage485',id='demo')
        self.assertRaises(ValueError,self.drive,'comfy_registry_dependencies485')
        self.assertRaises(ValueError,self.drive,'comfy_registry_manager_stage490')
        self.assertRaises(ValueError,self.drive,'comfy_registry_workflow_stage487',prepare_dependencies=True)
    def test_network_error_keeps_previous(self):
        old=self.drive('comfy_registry_stage485',id='demo');self.ver='2.0.0';fixture=self.fixture
        self.fixture=lambda url:OSError('offline') if url.startswith('https://cdn.comfy.org') else fixture(url)
        self.assertEqual(len(self.drive('comfy_registry_refresh485')['errors']),1)
        self.assertEqual(self.drive('comfy_registry_list485')['nodes'][0]['sha256'],old['sha256'])
    def test_native_bridge_repeated_calls(self):
        cc=shutil.which('cc');config=shutil.which('python3-config')
        if not cc or not config:self.skipTest('host C embedding SDK unavailable')
        driver=self.base/'driver.c';driver.write_text(r'''#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char *,const char *,const char *);
extern void avs_python_free(char *);
static char *readfile(const char *p){FILE *f=fopen(p,"rb");if(!f)return NULL;fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char *s=malloc(n+1);if(!s||fread(s,1,n,f)!=(size_t)n)return NULL;s[n]=0;fclose(f);return s;}
int main(int argc,char **argv){char *s=readfile(argv[2]);if(!s)return 2;for(int i=3;i<argc;i++){char *r=readfile(argv[i]);if(!r)return 3;char *out=avs_python_compile_graph(argv[1],s,r);free(r);if(!out)return 4;puts(out);avs_python_free(out);}free(s);return 0;}
''')
        exe=self.base/'host';flags=shlex.split(subprocess.check_output([config,'--embed','--cflags','--ldflags'],text=True));subprocess.run([cc,str(A/'bridge.c'),str(driver),'-o',str(exe),*flags],check=True,capture_output=True)
        home=subprocess.check_output([config,'--prefix'],text=True).strip()
        source=self.base/'source.py';source.write_text('import sys\nsys.path.insert(0,'+repr(str(A/'Packaging-E11c-25.0.zip'))+')\n'+SOURCE)
        base=dict(root=str(self.root),transport_stage=self.stage.name)
        search=dict(base,op='comfy_registry_search485',query='demo');url=self.step(search)['recipe']['url'];data=json.dumps(self.fixture(url)).encode();(self.stage/'response-0').write_bytes(data)
        requests=[search,dict(search,responses={url:{'file':'response-0','size':len(data)}}),dict(base,op='comfy_registry_list485')]
        paths=[]
        for i,r in enumerate(requests):p=self.base/f'req{i}.json';p.write_text(json.dumps(r));paths.append(str(p))
        result=subprocess.run([str(exe),home,str(source),*paths],capture_output=True,text=True,check=True,timeout=30)
        rows=[json.loads(line) for line in result.stdout.splitlines()];self.assertEqual(len(rows),3);self.assertTrue(all(r['ok'] for r in rows));self.assertEqual(rows[0]['recipe']['state'],'transport');self.assertEqual(rows[1]['recipe']['result']['nodes'][0]['id'],'demo');self.assertEqual(rows[2]['recipe']['result']['nodes'],[])

    def test_stage_root_guard(self):
        req={'op':'comfy_registry_list485','root':str(self.root),'transport_stage':'../outside'}
        ns={};exec(CODE,ns,ns);self.assertFalse(json.loads(ns['dispatch'](json.dumps(req)))['ok'])
        self.assertLess(len(SOURCE.encode()),100000)

if __name__=='__main__':unittest.main()
