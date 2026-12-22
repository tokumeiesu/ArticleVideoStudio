"""Legacy AivisHub catalogue contract + native CPython bridge fixtures.
No live network, Dart or ONNX execution is asserted here."""
import importlib.util,json,os,shlex,subprocess,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
ASSET=ROOT/'Flutter/assets/embedded_python/mobile_aivis_frontend.py'
spec=importlib.util.spec_from_file_location('hub280',ASSET);mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
ID='a59cb814-0083-4369-8542-f51a29e72af7'
ROW={'model_uuid':ID.upper(),'name':' 音源 ','license':{'type':'fixture'},'description':'x'*400}
class Hub(unittest.TestCase):
 def test_legacy_wrappers_and_aliases(self):
  for key in ('aivm_models','models','items','results','data'):
   self.assertEqual(mod._hub_catalog(json.dumps({key:[ROW]}))['models'],[{'id':ID,'name':'音源','license':'fixture','description':'x'*300}])
  self.assertEqual(mod._hub_catalog(json.dumps([{'id':ID,'title':'voice','license_name':'terms'}]))['models'][0]['license'],'terms')
 def test_duplicates_and_invalid(self):
  rows=[ROW,{'id':ID,'name':'duplicate'},{'id':'../../bad','name':'bad'},{'id':'0'*8+'-0000-0000-0000-'+'0'*12,'name':'bad'},{'id':ID,'name':''},None,42]
  self.assertEqual(len(mod._hub_catalog(json.dumps(rows))['models']),1)
  self.assertEqual(mod._hub_catalog('[]'),{'models':[]})
 def test_bounds_and_invalid_schema(self):
  rows=[{'id':f'{i+1:08x}-0000-0000-0000-000000000001','name':'z'*300} for i in range(40)]
  result=mod._hub_catalog(json.dumps(rows))['models'];self.assertEqual(len(result),30);self.assertEqual(len(result[0]['name']),160)
  for raw in ('{}','null','{"data":5}','[',' '*524289):
   self.assertFalse(json.loads(mod.dispatch(json.dumps({'op':'hub_catalog','raw':raw})))['ok'])
  self.assertFalse(json.loads(mod.dispatch(json.dumps({'op':'hub_catalog','raw':'[]','url':'https://example.com'})))['ok'])
 def test_real_cpython_bridges(self):
  with tempfile.TemporaryDirectory() as td:
   t=Path(td);(t/'source.py').write_text(ASSET.read_text());requests=[{'op':'hub_catalog','raw':json.dumps({'results':[ROW,ROW]})},{'op':'hub_catalog','raw':'{}'},{'op':'hub_catalog','raw':'[]'}];files=[]
   for i,r in enumerate(requests):p=t/f'{i}.json';p.write_text(json.dumps(r));files.append(p)
   (t/'harness.c').write_text(r'''
#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char*,const char*,const char*);
extern void avs_python_free(char*);
static char *load(const char*p){FILE*f=fopen(p,"rb");if(!f)exit(3);fseek(f,0,SEEK_END);long n=ftell(f);rewind(f);char*b=malloc(n+1);if(!b||fread(b,1,n,f)!=(size_t)n)exit(3);b[n]=0;fclose(f);return b;}
int main(int argc,char**argv){char*s=load(argv[2]);for(int i=3;i<argc;i++){char*r=load(argv[i]);char*out=avs_python_compile_graph(argv[1],s,r);free(r);if(!out)return 4;puts(out);avs_python_free(out);}free(s);return 0;}
''')
   flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));home=subprocess.check_output(['python3-config','--prefix'],text=True).strip();minor=f'{sys.version_info.major}.{sys.version_info.minor}'
   expected=[json.loads(mod.dispatch(json.dumps(r))) for r in requests]
   for bridge,defines in [('Core/embedded_python/bridge.c',['-DAVS_PRIVATE_HOME']),('Adapters/iOS/ApplePythonBridge264.c',['-pthread'])]:
    exe=t/(Path(bridge).stem+'-host');subprocess.run(['cc',*defines,'-DAVS_PY_MINOR="'+minor+'"',str(ROOT/bridge),str(t/'harness.c'),'-o',str(exe),*flags],check=True)
    out=subprocess.check_output([str(exe),home,str(t/'source.py'),*[str(p) for p in files]],text=True,timeout=30,env=dict(os.environ,PYTHONPATH='/invalid',PYTHONHOME='/invalid'))
    self.assertEqual([json.loads(x) for x in out.splitlines()],expected)
 def test_source_contract(self):
  dart=(ROOT/'Flutter/lib/bundled_aivis_frontend.dart').read_text();settings=(ROOT/'Flutter/lib/environment_setup.dart').read_text();hub=dart.split('Future<bool> setupBundledAivisHub',1)[1]
  self.assertIn('aivisHubEnvironment:item',settings);self.assertIn("if(source=='hub')return await setupBundledAivisHub(context)",dart)
  self.assertIn('req.followRedirects=false',dart);self.assertIn('_hubHosts.contains(uri.host)',dart);self.assertIn("{'model_type':'AIVMX'}",dart)
  self.assertLess(hub.index('if(approve!=true)'),hub.index('await _trialAivis'));self.assertLess(hub.index("await _trialAivis({...meta"),hub.index("acoustic279.ready"));self.assertLess(hub.index('acoustic279.ready'),hub.index('await stage.rename(dest.path)'));self.assertIn('await staging.delete(recursive:true)',hub)
if __name__=='__main__':unittest.main(verbosity=2)
