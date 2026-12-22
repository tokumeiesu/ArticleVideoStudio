"""Mobile in-process transport and dependency preflight; fixtures, not upstream execution."""
import asyncio, importlib.util, json, os, shlex, shutil, socket, subprocess, sys, tempfile, time, unittest, urllib.request, urllib.error
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]
import comfy_mobile492 as m
spec=importlib.util.spec_from_file_location('fixture492',Path(__file__).with_name('comfy_frontend481.py'))
f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)
TOKEN='0123456789abcdef'*2

def wait_ready(session,process):
    deadline=time.monotonic()+10
    while time.monotonic()<deadline:
        if (session/'ready.json').is_file():return json.loads((session/'ready.json').read_text())
        if process.poll() is not None:raise AssertionError(process.communicate())
        time.sleep(.02)
    raise AssertionError('no listener receipt')

def exchange(session,process):
    ready=wait_ready(session,process);assert ready['nonce']==TOKEN
    url='http://127.0.0.1:'+str(ready['port'])
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
    for path in ('/object_info','/avs-mobile-probe/wrong'):
        try:opener.open(url+path,timeout=3);raise AssertionError('unexpected route')
        except urllib.error.HTTPError as e:assert e.code==404;e.close()
    with opener.open(url+'/avs-mobile-probe/'+TOKEN,timeout=3) as response:
        assert json.load(response)==dict(kind='avs-mobile-transport492',nonce=TOKEN,backend=False)
    return ready['port']

class MobileTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name).resolve();self.probes=self.root/'comfy-mobile-probe-v1';self.probes.mkdir()
    def session(self,n='a'):
        path=self.probes/('session-'+n);path.mkdir();return path
    def candidate(self):
        fixture=f.FrontendTests();fixture.setUp();self.addCleanup(fixture.doCleanups)
        p=fixture.wheel();fixture.install(p)
        req=dict(op='mobile_preflight492',root=str(fixture.root),commit=fixture.commit,source_sha256=f.digest(fixture.candidate/'source.zip'),wheel_sha256=f.digest(p))
        return fixture,req
    def package(self,site,name,version,extra=''):
        p=site/(name+'-'+version+'.dist-info');p.mkdir();(p/'METADATA').write_text(f'Name: {name}\nVersion: {version}\n{extra}\n')
    def test_preflight_reports_metadata_and_missing_without_import(self):
        fixture,req=self.candidate();site=self.root/'site';site.mkdir();self.package(site,'torch','1.0');self.package(site,'future','2.0','Provides-Extra: extra\nRequires-Dist: missing; extra == "extra"')
        with patch.object(m,'bundled_sites492',return_value=[site]):
            result=m.mobile_preflight492(req)
        self.assertTrue(any(x.startswith('version mismatch: torch') for x in result['issues']));self.assertTrue(any(x.startswith('missing: missing') for x in result['issues']));self.assertFalse(result['runtime_ready']);self.assertFalse(result['executed']);self.assertEqual(result['code_policy'],'app-bundled-only')
    def test_candidate_identity_mismatch(self):
        _,req=self.candidate()
        for key in ('source_sha256','wheel_sha256'):
            with self.assertRaisesRegex(ValueError,'identity changed'):m.mobile_preflight492(dict(req,**{key:'0'*64}))
    def test_bundled_paths_only(self):
        home=self.root/'home';home.mkdir();site=home/'site';site.mkdir();other=self.root/'other';other.mkdir()
        with patch.object(sys,'prefix',str(home)),patch.object(sys,'path',[str(site),str(other),'',str(site)]):
            self.assertEqual(m.bundled_sites492(),[site])
    def test_invalid_session_rejected(self):
        session=self.session();req=dict(op='mobile_transport492',nonce=TOKEN,session=str(session))
        for bad in (dict(req,nonce='bad'),dict(req,session=str(self.root))):self.assertFalse(json.loads(m.dispatch(json.dumps(bad)))['ok'])
        (session/'ready.json').write_text('{}');self.assertFalse(json.loads(m.dispatch(json.dumps(req)))['ok'])
    def test_real_async_transport(self):
        session=self.session();req=dict(op='mobile_transport492',nonce=TOKEN,session=str(session))
        code='import comfy_mobile492 as m,sys;print(m.dispatch(sys.argv[1]),flush=True)'
        env=dict(os.environ,PYTHONPATH=os.pathsep.join([str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]))
        process=subprocess.Popen([sys.executable,'-BP','-c',code,json.dumps(req)],cwd=self.root,env=env,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        try:
            port=exchange(session,process);stdout,err=process.communicate(timeout=10);self.assertEqual(process.returncode,0,err)
            self.assertTrue(json.loads(stdout)['recipe']['listener_closed'])
            with self.assertRaises(OSError):socket.create_connection(('127.0.0.1',port),timeout=1)
        finally:
            if process.poll() is None:process.kill();process.communicate()
    def test_timeout_closes_listener(self):
        session=self.session()
        with self.assertRaisesRegex(ValueError,'timed out'):
            asyncio.run(m.loopback492(session,TOKEN,timeout=.05))
        port=json.loads((session/'ready.json').read_text())['port']
        with self.assertRaises(OSError):socket.create_connection(('127.0.0.1',port),timeout=1)
    def test_concatenated_dispatch(self):
        _,req=self.candidate();namespace={};code='\n'.join((ASSETS/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py'))
        self.assertLess(len(code.encode()),100000)
        exec(code,namespace);result=json.loads(namespace['dispatch'](json.dumps(req)))
        self.assertTrue(result['ok'],result);self.assertFalse(result['recipe']['runtime_ready'])

    def native_abi(self,bridge,private):
        config=shutil.which('python3-config');cc=shutil.which('cc')
        if not config or not cc:self.skipTest('local C embedding SDK unavailable')
        home=subprocess.check_output([config,'--prefix'],text=True).strip();minor=subprocess.check_output([config,'--extension-suffix'],text=True).strip().split('-')[1];minor=minor[0]+'.'+minor[1:]
        flags=shlex.split(subprocess.check_output([config,'--embed','--cflags','--ldflags'],text=True))
        c=self.root/'driver.c';c.write_text(r'''
#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char *,const char *,const char *);
extern void avs_python_free(char *);
static char *readfile(const char *p){FILE *f=fopen(p,"rb");if(!f)return NULL;fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char *s=malloc(n+1);if(!s||fread(s,1,n,f)!=(size_t)n)return NULL;s[n]=0;fclose(f);return s;}
int main(int argc,char **argv){char *s=readfile(argv[2]);if(!s)return 2;for(int i=3;i<argc;i++){char *r=readfile(argv[i]);if(!r)return 3;char *o=avs_python_compile_graph(argv[1],s,r);free(r);if(!o)return 4;puts(o);fflush(stdout);avs_python_free(o);}free(s);return 0;}
''')
        exe=self.root/'driver';subprocess.run([cc,str(bridge),str(c),'-o',str(exe),'-pthread',f'-DAVS_PY_MINOR="{minor}"',*(['-DAVS_PRIVATE_HOME'] if private else []),*flags],check=True,capture_output=True)
        # Host test injects the same vendored packaging archive normally included in the signed mobile Python stdlib.
        source=self.root/'bundled.py';source.write_text('import sys\nsys.path.insert(0,'+repr(str(ASSETS/'Packaging-E11c-25.0.zip'))+')\n'+'\n'.join((ASSETS/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py')))
        sessions=[self.session('first'),self.session('second')];requests=[]
        for i,s in enumerate(sessions):
            q=self.root/f'{i}.json';q.write_text(json.dumps(dict(op='mobile_transport492',session=str(s),nonce=TOKEN)));requests.append(str(q))
        _,preflight=self.candidate();q=self.root/'preflight.json';q.write_text(json.dumps(preflight));requests.insert(1,str(q))
        process=subprocess.Popen([str(exe),home,str(source),*requests],cwd=self.root,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        try:
            ports=[exchange(s,process) for s in sessions];out,err=process.communicate(timeout=10);self.assertEqual(process.returncode,0,err)
            rows=[json.loads(l) for l in out.splitlines()];self.assertEqual(len(rows),3)
            self.assertTrue(all(r['ok'] and r['recipe']['listener_closed'] and not r['recipe']['runtime_ready'] for r in (rows[0],rows[2])),rows)
            self.assertTrue(rows[1]['ok'],rows[1]);self.assertFalse(rows[1]['recipe']['runtime_ready'])
            self.assertEqual(rows[1]['recipe']['commit'],preflight['commit'])
            for port in ports:
                with self.assertRaises(OSError):socket.create_connection(('127.0.0.1',port),timeout=1)
        finally:
            if process.poll() is None:process.kill();process.communicate()
    def test_android_bridge_repeated_init_finalize(self):self.native_abi(ROOT/'Core/embedded_python/bridge.c',True)
    def test_ios_bridge_persistent_interpreter(self):self.native_abi(ROOT/'Adapters/iOS/ApplePythonBridge264.c',False)

if __name__=='__main__':unittest.main(verbosity=2)
