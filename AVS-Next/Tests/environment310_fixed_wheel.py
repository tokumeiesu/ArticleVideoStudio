"""Android fixed pure-wheel probes. Host fixture pins are injected only in tests.
Use real installed six/idna source repacked into wheels, not official archives.
"""
import base64,copy,hashlib,importlib.metadata,io,json,os,pathlib,runpy,shlex,shutil,subprocess,sys,tempfile,unittest,zipfile
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Flutter/assets/embedded_python'
if __name__=='__main__' and not sys.flags.no_site:os.execv(sys.executable,[sys.executable,'-I','-S','-B',__file__])
W=runpy.run_path(str(ROOT/'Tests/environment285_mobile_wheels.py'));G=W['G']
PINS=copy.deepcopy(G['FIXED_PROBES310'])

def real_fixture(module):
    site=pathlib.Path(sys.executable).parent.parent/'lib'/f'python{sys.version_info.major}.{sys.version_info.minor}'/'site-packages'
    dist=next(importlib.metadata.Distribution.discover(name=module,path=[str(site)]));p=dict(PINS[module]);assert dist.version==p['version'],(module,dist.version)
    buf=io.BytesIO()
    with zipfile.ZipFile(buf,'w',compression=zipfile.ZIP_DEFLATED) as z:
        for f in dist.files:
            n=str(f);parts=n.split('/')
            if any(x in ('..','.') for x in parts) or n.endswith(('.pyc','.pyo')):continue
            if n.startswith(module+'/') or n==module+'.py' or parts[0].endswith('.dist-info'):
                path=dist.locate_file(f)
                if path.is_file():z.writestr(n,path.read_bytes())
    data=buf.getvalue();p['sha256']=hashlib.sha256(data).hexdigest();return p,data

class FixedWheel(unittest.TestCase):
    def setUp(self):
        self.t=tempfile.TemporaryDirectory();self.addCleanup(self.t.cleanup)
        self.root=pathlib.Path(self.t.name)/'fixed-probes310';self.fixture={m:real_fixture(m) for m in PINS}
        # The host has the actual package sources; do not permit the test pins in product code.
        self.p=patch.dict(G['FIXED_PROBES310'],{m:p for m,(p,d) in self.fixture.items()},clear=True);self.p.start();self.addCleanup(self.p.stop)
    def call(self,op,module='six',platform='android',**kwargs):
        q=dict(op=op,module=module,root=str(self.root/module/'mobile-wheel-cache285'));q.update(kwargs)
        with patch.dict(G,{'_fixed_android310':lambda:platform=='android'}):return json.loads(G['dispatch'](json.dumps(q)))
    def good(self,op,module='six',**kwargs):
        r=self.call(op,module,**kwargs);self.assertTrue(r['ok'],r);return r['recipe']
    def stage(self,m='six'):
        p,d=self.fixture[m];plan=self.good('fixed_plan',m);self.assertFalse(plan['cached']);self.assertFalse(plan['executed']);a=dict(lock=plan['lock'],approved=True)
        raw=W['metadata'](p,d);self.assertEqual(self.good('fixed_file',m,**a,raw=json.dumps(raw))['size'],len(d));self.good('fixed_stage',m,**a,data=base64.b64encode(d).decode());return a
    def test_real_six_and_idna(self):
        for m in PINS:
            a=self.stage(m);self.assertTrue(self.good('fixed_plan',m)['cached']);before=sys.path[:],sys.meta_path[:],sys.path_hooks[:]
            for _ in range(2):
                r=self.good('fixed_execute',m,**a);self.assertTrue(r['execution_verified']);self.assertTrue(r['executed']);self.assertEqual(r['module'],m);self.assertEqual(r['lock'],a['lock'])
                self.assertEqual((sys.path,sys.meta_path,sys.path_hooks),before);self.assertFalse(any(n==m or n.startswith(m+'.') for n in sys.modules));self.assertFalse(list(self.root.rglob('.fixed-job-*')));self.assertFalse(any('.fixed-job-' in str(k) for k in sys.path_importer_cache))
    def test_non_android_refuses(self):
        for target in ('ios','linux','darwin','win32'):
            self.assertFalse(self.call('fixed_plan',platform=target)['ok'])
    def test_approval_and_extra_fields(self):
        a=self.stage();self.assertFalse(self.call('fixed_execute',lock=a['lock'],approved=False)['ok']);self.assertFalse(self.call('fixed_execute',**a,code='print(1)')['ok']);self.assertFalse(self.call('fixed_execute',**a,root=str(self.root/'wrong'/'mobile-wheel-cache285'))['ok']);self.assertFalse(self.call('fixed_plan','arbitrary')['ok']);self.assertFalse(self.call('import_check',**a)['ok'])
    def test_changed_lock_and_hash(self):
        a=self.stage();bad=copy.deepcopy(a['lock']);bad['packages'][0]['sha256']='a'*64;self.assertFalse(self.call('fixed_execute',lock=bad,approved=True)['ok']);p,d=self.fixture['six'];self.assertFalse(self.call('fixed_stage',**a,data=base64.b64encode(d+b'x').decode())['ok']);self.assertTrue(self.good('fixed_execute',**a)['executed'])
    def test_corrupt_repair(self):
        a=self.stage();p,d=self.fixture['six'];path=self.root/'six/mobile-wheel-cache285'/(p['sha256']+'.whl');path.write_bytes(b'bad');self.assertFalse(self.good('fixed_plan')['cached']);self.assertFalse(self.call('fixed_execute',**a)['ok']);self.good('fixed_stage',**a,data=base64.b64encode(d).decode());self.assertTrue(self.good('fixed_execute',**a)['executed'])
    def test_existing_module_and_cache_link_refused(self):
        from types import ModuleType
        a=self.stage();existing=ModuleType('six')
        with patch.dict(sys.modules,{'six':existing}):
            self.assertFalse(self.call('fixed_execute',**a)['ok']);self.assertIs(sys.modules['six'],existing)
        p,d=self.fixture['six'];path=self.root/'six/mobile-wheel-cache285'/(p['sha256']+'.whl');path.unlink();outside=path.parent/'outside';outside.write_bytes(d);path.symlink_to(outside)
        self.assertFalse(self.call('fixed_execute',**a)['ok']);self.assertFalse(self.call('fixed_stage',**a,data=base64.b64encode(d).decode())['ok']);self.assertEqual(outside.read_bytes(),d)
    def test_general_cache_preserved(self):
        ordinary=pathlib.Path(self.t.name)/'mobile-wheel-cache285';ordinary.mkdir();marker=ordinary/'lock.json';marker.write_text('ordinary-lock')
        a=self.stage();self.assertTrue(self.good('fixed_execute',**a)['executed']);self.assertEqual(marker.read_text(),'ordinary-lock');self.assertFalse((self.root/'six/mobile-wheel-cache285/lock.json').exists())
    def test_failed_probe_cleanup(self):
        a=self.stage();before=sys.path[:],sys.meta_path[:],sys.path_hooks[:]
        with patch.dict(G,{'fixed_probe310':lambda *args: (_ for _ in ()).throw(ValueError('probe failed'))}):self.assertFalse(self.call('fixed_execute',**a)['ok'])
        self.assertEqual((sys.path,sys.meta_path,sys.path_hooks),before);self.assertNotIn('six',sys.modules);self.assertFalse(list(self.root.rglob('.fixed-job-*')));self.assertTrue(self.good('fixed_execute',**a)['executed'])
    @unittest.skipUnless(shutil.which('cc') and shutil.which('python3-config'),'C embedding SDK required')
    def test_native_host_bridge(self):
        t=pathlib.Path(self.t.name);requests=[]
        for m in PINS:
            a=self.stage(m);r=t/(m+'.json');r.write_text(json.dumps(dict(op='fixed_execute',module=m,root=str(self.root/m/'mobile-wheel-cache285'),**a)));requests.extend([r,r])
        # Real host C ABI initialization/finalization, test-only pins and Android
        # capability override. The unmodified product dispatcher rejects Linux.
        source=t/'dispatch.py';source.write_text('import sys\nsys.path[:0]='+repr([str(A/'Packaging-E11c-25.0.zip'),str(A)])+'\n'+(A/'dependency_setup.py').read_text()+'\n'+(A/'mobile_wheels285.py').read_text())
        harness=t/'harness.c';harness.write_text(r'''
#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char*,const char*,const char*);
extern void avs_python_free(char*);
static char *load(const char*p){FILE*f=fopen(p,"rb");if(!f)exit(3);fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char*b=malloc(n+1);if(!b||fread(b,1,n,f)!=(size_t)n)exit(3);b[n]=0;fclose(f);return b;}
int main(int argc,char**argv){char*s=load(argv[2]);for(int i=3;i<argc;i++){char*r=load(argv[i]);char*out=avs_python_compile_graph(argv[1],s,r);free(r);if(!out)return 4;puts(out);avs_python_free(out);}free(s);return 0;}
''')
        flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));home=subprocess.check_output(['python3-config','--prefix'],text=True).strip();exe=t/'host'
        subprocess.run(['cc',str(ROOT/'Core/embedded_python/bridge.c'),str(harness),'-o',str(exe),*flags],check=True)
        def replies():return [json.loads(line) for line in subprocess.check_output([str(exe),home,str(source),*map(str,requests)],text=True,timeout=30).splitlines()]
        self.assertTrue(all(not r['ok'] for r in replies()))
        with source.open('a') as f:f.write('\nFIXED_PROBES310='+repr({m:p for m,(p,d) in self.fixture.items()})+'\ndef _fixed_android310():return True\n')
        result=replies();self.assertEqual(len(result),4);self.assertTrue(all(r['ok'] and r['recipe']['execution_verified'] for r in result),result)
        self.assertEqual([r['recipe']['module'] for r in result],['six','six','idna','idna'])
    def test_pins_legacy_and_gui(self):
        self.assertEqual(PINS['six']['sha256'],'4721f391ed90541fddacab5acf947aa0d3dc7d27b2e1e8eda2be8970586c3274');self.assertEqual(PINS['idna']['sha256'],'466e48829084efe2548012b855df21540b96f2e20e51bd124c851536556a592c');self.assertEqual((A/'avs_dependencies_e11c.py').read_bytes(),(ROOT.parent/'Source/Common/avs_dependencies_e11c.py').read_bytes())
        # Keep this isolated -I -S test independent of the host test import path.
        old=(ROOT.parent/'Source/Common/avs_graph_e11c4c.py').read_bytes();new=(A/'avs_graph_e11c4c.py').read_bytes()
        self.assertEqual(new.split(b'def execute_custom(',1)[0],old.split(b'def execute_custom(',1)[0]);self.assertTrue(new[new.index(b'def _cached('):].startswith(old[old.index(b'def _cached('):]))
        for f in [ROOT/'Flutter/lib/platform/native_library.dart',*ROOT.glob('Adapters/*/native_library.dart')]:self.assertIn('bundledFixedWheelExecutionSupported=>'+str(f.parent.name=='Android').lower(),f.read_text())
        self.assertIn('verifyBundledFixedWheel(context)',(ROOT/'Flutter/lib/environment_setup.dart').read_text());self.assertIn('approveWheelCode(context,lock',(ROOT/'Flutter/lib/bundled_wheels.dart').read_text());self.assertIn("MemoryNeed('固定純Python実行検査'",(ROOT/'Flutter/lib/embedded_ai_runtime.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
