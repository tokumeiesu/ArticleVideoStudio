"""iOS fixed archive layout/attachment and persistent native bridge host tests.
Fixture Mach-O images are NOT executable iOS binaries; no SDK/device/signing claim.
"""
import base64,hashlib,json,os,plistlib,shlex,shutil,struct,subprocess,sys,tarfile,tempfile,unittest,zlib
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];adapter=ROOT/'Adapters/iOS';sys.path.insert(0,str(adapter))
import ios_python_bundle as b,ios_ditto as d,python_build264 as n
ASSETS=ROOT/'Flutter/assets/embedded_python'
def thin(kind=6,platform=2):
    cmd=struct.pack('<6I',0x32,24,platform,0x00100000,0x001b0000,0)
    return struct.pack('<8I',0xfeedfacf,d.ARM64,0,kind,1,len(cmd),0,0)+cmd
class Bundle(unittest.TestCase):
    def setUp(self):
        td=tempfile.TemporaryDirectory();self.addCleanup(td.cleanup);self.r=Path(td.name)
    def fixture(self,split=True):
        x=self.r/'extracted';xc=x/'Python.xcframework';sl=xc/'ios-arm64';fw=sl/'Python.framework';fw.mkdir(parents=True)
        (xc/'Info.plist').write_bytes(plistlib.dumps({'AvailableLibraries':[{'LibraryIdentifier':'ios-arm64','LibraryPath':'Python.framework','SupportedPlatform':'ios','SupportedArchitectures':['arm64']},{'LibraryIdentifier':'ios-arm64-simulator','LibraryPath':'Python.framework','SupportedPlatform':'ios','SupportedPlatformVariant':'simulator','SupportedArchitectures':['arm64']}]}))
        (fw/'Python').write_bytes(thin());(fw/'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable':'Python','CFBundlePackageType':'FMWK','CFBundleIdentifier':'org.python.Python'}))
        common=(xc if split else sl)/'lib/python3.15';device=sl/('lib-arm64' if split else 'lib')/'python3.15'
        (common/'encodings').mkdir(parents=True);(common/'encodings/__init__.py').write_text('# fixture');(common/'LICENSE.txt').write_text('fixture license');(device/'lib-dynload').mkdir(parents=True)
        for name in ('_ssl','_sqlite3','zlib','_struct','binascii'):(device/'lib-dynload'/f'{name}.cpython-315-ios.so').write_bytes(thin())
        (device/'lib-dynload/_ssl.xcprivacy').write_bytes(plistlib.dumps({'NSPrivacyTracking':False}))
        return x,device
    def stage(self,x):
        stage=self.r/'stage';_,_,report=b.stage_python(x,stage);bridge=self.r/'bridge';bridge.write_bytes(thin());b.framework(stage,'AvsPythonBridge',bridge);n.add_shared(stage,ASSETS);self.assertEqual(d.verify_bundle(stage)['status'],'PASS');return stage,report
    def test_split_and_attach(self):
        x,_=self.fixture();stage,report=self.stage(x);self.assertEqual(report['layout'],'split');self.assertEqual(len(report['extensions']),5)
        app=self.r/'日本語 AVS.app';app.mkdir();self.assertGreater(b.attach(stage,app),10);self.assertGreater(n.verify_resources(app),10)
        home=app/'python/lib/python3.15';self.assertEqual((home/'avs_graph_e11c4c.py').read_bytes(),(ASSETS/'avs_graph_e11c4c.py').read_bytes());self.assertTrue((home/'_avs_packaging_e11c/version.py').is_file())
        self.assertTrue((app/'Frameworks/_ssl.framework/PrivacyInfo.xcprivacy').is_file());marker=home/'lib-dynload/_ssl.cpython-315-ios.fwork';self.assertTrue((app/marker.read_text()).is_file())
        (home/'encodings/__init__.py').write_text('modified');self.assertRaises(ValueError,n.verify_resources,app)
    def test_legacy_layout(self):
        x,_=self.fixture(False);stage,report=self.stage(x);self.assertEqual(report['layout'],'legacy');self.assertGreater(n.verify_resources(stage),10)
    def test_simulator_rejected(self):
        x,device=self.fixture();(device/'lib-dynload/zlib.cpython-315-ios.so').write_bytes(thin(platform=7));self.assertRaises(ValueError,b.stage_python,x,self.r/'stage')
    def test_missing_extension_rejected(self):
        x,device=self.fixture();(device/'lib-dynload/zlib.cpython-315-ios.so').unlink();self.assertRaisesRegex(ValueError,'Missing required',b.stage_python,x,self.r/'stage')
    def test_missing_framework_rejected(self):
        x,_=self.fixture();stage,_=self.stage(x);(stage/'Frameworks/_ssl.framework/_ssl').unlink();self.assertRaises(ValueError,n.verify_resources,stage)
    def test_collision_rejected(self):
        x,_=self.fixture();stage,_=self.stage(x);app=self.r/'AVS.app';(app/'Frameworks/Python.framework').mkdir(parents=True);self.assertRaises(ValueError,b.attach,stage,app);self.assertFalse((app/'python').exists())
    def test_archive_hash_and_traversal(self):
        a=self.r/'archive.tar.gz';f=self.r/'data';f.write_bytes(b'data')
        with tarfile.open(a,'w:gz') as t:t.add(f,arcname='../escape')
        self.assertRaisesRegex(ValueError,'Unverified',b.unpack,a,self.r/'extract')
        with patch.object(b,'SHA',b.digest(a)):self.assertRaises(ValueError,b.unpack,a,self.r/'extract')
        self.assertFalse((self.r/'escape').exists())
    def test_adapter_source(self):
        s=(adapter/'native_library.dart').read_text();g=(ROOT/'Flutter/lib/embedded_ai_runtime.dart').read_text();a=(adapter/'build_adapter.py').read_text()
        self.assertIn('bundledWorkflowSupported=>true',s);self.assertIn('AvsPythonBridge.framework/AvsPythonBridge',s);self.assertIn('prepareBundledWorkflowHome()',g);self.assertIn('python_bundle().attach',a);self.assertIn('python_bundle().verify_resources',a)

@unittest.skipUnless(sys.platform=='linux' and shutil.which('cc') and shutil.which('python3-config'),'Linux C embedding toolchain required')
class Native(unittest.TestCase):
    def test_persistent_bridge(self):
        with tempfile.TemporaryDirectory(prefix='avs264-') as tmp:
            r=Path(tmp);a=r/'assets';shutil.copytree(ASSETS,a);shutil.copyfile(ROOT/'Flutter/assets/ai_runtime/workflow.py',a/'workflow.py')
            if subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),'--sdk']).returncode:self.skipTest('matching CPython SDK unavailable')
            subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),str(r/'private'),shutil.which('cc'),str(a)],check=True)
            home=r/'private/installed';minor=json.loads((home/'receipt.json').read_text())['minor'];lib=r/'bridge.so'
            flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));subprocess.run(['cc','-shared','-fPIC','-pthread','-DAVS_PY_MINOR="'+minor+'"',str(adapter/'ApplePythonBridge264.c'),'-o',str(lib),*flags],check=True)
            # ctypes must run in a non-Python host: initialized interpreter already exists in this process.
            harness=r/'harness.c';harness.write_text(r'''
#include <stdio.h>
#include <stdlib.h>
#include <pthread.h>
extern char *avs_python_compile_graph(const char*,const char*,const char*);
extern void avs_python_free(char*);
static const char *home,*source,*request;static int bad;
static void *work(void *unused){(void)unused;char *v=avs_python_compile_graph(home,source,request);if(!v){bad=1;return NULL;}puts(v);avs_python_free(v);return NULL;}
int main(int argc,char **argv){if(argc!=4)return 2;home=argv[1];source=argv[2];request=argv[3];pthread_t t;for(int i=0;i<3;i++){if(pthread_create(&t,NULL,work,NULL)||pthread_join(t,NULL))return 3;}if(avs_python_compile_graph("/wrong-home",source,request))return 4;return bad;}
''');exe=r/'harness';subprocess.run(['cc','-pthread','-DAVS_PY_MINOR="'+minor+'"',str(adapter/'ApplePythonBridge264.c'),str(harness),'-o',str(exe),*flags],check=True)
            graph={'1':{'class_type':'EmptyImage','inputs':{'width':7,'height':3,'batch_size':1,'color':0x102030}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'日本語'}}}
            def call(req,source=(ASSETS/'mobile_builtin.py').read_text()):
                rows=subprocess.check_output([str(exe),str(home),source,json.dumps(req)],text=True,timeout=30).splitlines();self.assertEqual(len(rows),3);return [json.loads(x) for x in rows]
            results=call({'op':'builtin','workflow':graph});self.assertEqual(results[0],results[1]);self.assertEqual(results[1],results[2]);o=results[0]['recipe']['outputs'][0];self.assertEqual(o['rgb'],0xefdfcf)
            data=base64.b64decode(o['png']);i=8;compressed=b''
            while i<len(data):
                size=struct.unpack_from('>I',data,i)[0];kind=data[i+4:i+8];part=data[i+8:i+8+size];self.assertEqual(zlib.crc32(kind+part)&0xffffffff,struct.unpack_from('>I',data,i+8+size)[0]);i+=size+12
                if kind==b'IDAT':compressed+=part
            self.assertEqual(zlib.decompress(compressed),(b'\0'+b'\xef\xdf\xcf'*7)*3)
            self.assertTrue(all(not x['ok'] for x in call({'op':'custom_execute','workflow':graph})))
            from environment298_graph_batch import solid,batch
            results=call({'op':'builtin','workflow':solid()});self.assertTrue(all(x['ok'] and [o['rgb'] for o in x['recipe']['outputs']]==[0x800080,0x7fff7f] for x in results))
            source=(a/'workflow.py').read_text()+'\n'+(a/'workflow_extension.py').read_text();results=call(dict(workflow=json.dumps(batch()),node='',prompt='',batch=True),source);self.assertTrue(all(x['ok'] and len(x['recipe']['outputs'])==2 for x in results))
            wheel_source=(a/'dependency_setup.py').read_text()+'\n'+(a/'mobile_wheels285.py').read_text()
            results=call({'op':'resolve','requirements':'packaging==25.0','catalog':{},'releases':{}},wheel_source)
            self.assertTrue(all(x['ok'] and x['recipe']['state']=='metadata' and x['recipe']['name']=='packaging' and x['recipe']['executed'] is False for x in results))
            self.assertEqual(results[0],results[1]);self.assertEqual(results[1],results[2])
            probe='import sys,json\ndef dispatch(raw): return json.dumps({"isolated":sys.flags.isolated,"site":sys.flags.no_site,"paths":sys.path})'
            self.assertTrue(all(x['isolated'] and x['site'] and x['paths']==[str(home/'lib'/('python'+minor)),str(home/'lib'/('python'+minor)/'lib-dynload')] for x in call({},probe)))
if __name__=='__main__':unittest.main(verbosity=2)
