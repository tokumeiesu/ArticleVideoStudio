"""Android CPython staging and actual JVM extraction tests, no Android SDK required.
The fixed official archive is NOT downloaded by this test.
"""
import hashlib,io,importlib.util,json,os,shutil,struct,subprocess,sys,tarfile,tempfile,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];adapter=ROOT/'Adapters/Android';sys.path.insert(0,str(adapter))
import python_stage263 as s
import python_build263 as b

def tar_fixture(path,extra=()):
    elf=b'\x7fELF\x02\x01'+b'\x00'*10+struct.pack('<HH',3,183)+b'\x00'*44
    entries=[('python/prefix/lib/libpython3.14.so',elf),('python/prefix/lib/libcrypto_python.so',elf),('python/prefix/include/python3.14/Python.h',b'fixture'),('python/prefix/lib/python3.14/encodings/__init__.py',b'# fixture'),('python/prefix/lib/python3.14/lib-dynload/_ssl.so',elf),('python/LICENSE',b'fixture license')]
    with tarfile.open(path,'w:gz') as t:
        root=tarfile.TarInfo('.');root.type=tarfile.DIRTYPE;t.addfile(root)
        for n,data in entries+list(extra):
            item=tarfile.TarInfo(n);item.size=len(data);t.addfile(item,io.BytesIO(data))

def manifest(p):
    with zipfile.ZipFile(p) as z:return b.digest(p)+'\n'+'\n'.join(hashlib.sha256(z.read(n)).hexdigest()+'  '+n for n in sorted(z.namelist()))+'\n'

with tempfile.TemporaryDirectory(prefix='avs263-') as tmp:
    d=Path(tmp);archive=d/'fixture.tar.gz';tar_fixture(archive);stage=d/'stage';s.stage(archive,stage,adapter/'avs_worker_e10a.py',expected=b.digest(archive));asset=stage/b.ASSET
    assert (stage/'lib/libpython3.14.so').exists() and (stage/'lib/libcrypto_python.so').exists()
    with zipfile.ZipFile(asset) as z:
        for n in ('avs_dependencies_e11c.py','avs_graph_e11c4c.py'):assert z.read('lib/python3.14/'+n)==(ROOT/'Flutter/assets/embedded_python'/n).read_bytes()
        assert z.read('lib/python3.14/avs_worker_e10a.py')==(adapter/'avs_worker_e10a.py').read_bytes()
        assert z.read('lib/python3.14/avs_japanese_frontend343.py')==(ROOT/'Flutter/assets/embedded_python/avs_japanese_frontend343.py').read_bytes()
    print('[PASS] Avalonia staging code, ARM64 ELF/headers, root directory marker, canonical worker/resolver/graph/vendor')
    for i,(extra,expected) in enumerate([([],s.SHA),([('../escape',b'x')],None),([('python/prefix/lib/libpython3.14.so',b'x')],None),([('python/prefix/lib/python3.14/lib-dynload/bad.so',b'x')],None)]):
        p=d/f'bad{i}.tar.gz';tar_fixture(p,extra)
        try:s.stage(p,d/f'bad{i}',adapter/'avs_worker_e10a.py',expected=expected or b.digest(p))
        except ValueError:pass
        else:raise AssertionError('unsafe archive accepted')
    print('[PASS] pinned SHA, traversal, duplicate/invalid native entry rejected')
    assets=d/'assets';assets.mkdir();shutil.copy2(asset,assets/b.ASSET);(assets/(b.ASSET+'.sha256')).write_text(manifest(asset))
    apk=d/'fixture.apk'
    with zipfile.ZipFile(apk,'w') as z:
        for n in ('libpython3.14.so','libavs_python_validation.so'):z.writestr('lib/arm64-v8a/'+n,b'fixture')
        for p in assets.iterdir():z.write(p,'assets/'+p.name)
    with zipfile.ZipFile(apk) as z:b.verify(z)
    print('[PASS] APK embedded library and asset digest gate (fixture APK)')
    kotlin=shutil.which('kotlinc');java=shutil.which('java')
    if kotlin and java:
        runner=d/'Runner.kt';runner.write_text('''import java.io.File
fun main(args: Array<String>) {
 val assets=File(args[0]); val files=File(args[1]);files.mkdirs()
 var zipReads=0
 fun prepare()=AvsPythonAssets263.prepare(files){name -> if(name.endsWith(".zip"))zipReads++;File(assets,name).inputStream()}
 val home=prepare();check(zipReads==1);check(File(home,"lib/python3.14/encodings/__init__.py").isFile)
 check(prepare()==home && zipReads==1)
 File(home,"lib/python3.14/encodings/__init__.py").writeText("changed")
 check(prepare()==home && zipReads==2);check(File(home,"lib/python3.14/encodings/__init__.py").readText()=="# fixture")
 check(home.parentFile!!.listFiles()!!.any{it.name.startsWith("damaged-")})
 val corrupt=File(assets,"avs-python-e10a.zip");corrupt.appendText("bad")
 File(home,"lib/python3.14/encodings/__init__.py").writeText("damaged again")
 check(runCatching{prepare()}.isFailure);check(File(home,"lib/python3.14/encodings/__init__.py").readText()=="damaged again")
 File(assets,"avs-python-e10a.zip.sha256").appendText("0".repeat(64)+"  lib/python3.14/../escape\\n")
 check(runCatching{prepare()}.isFailure)
 println("[PASS] JVM extraction, verified offline reuse, damaged home repair/preservation, corrupt archive and traversal rejected")
}
''');jar=d/'runner.jar';subprocess.run([kotlin,str(adapter/'AvsPythonAssets263.kt'),str(runner),'-include-runtime','-d',str(jar)],check=True,timeout=90);subprocess.run([java,'-jar',str(jar),str(assets),str(d/'日本語 home')],check=True,timeout=60)
    else:print('[SKIP] Kotlin/JVM not installed; no extraction execution claimed')
    # source integration (not Flutter or APK execution)
    gui=(ROOT/'Flutter/lib/embedded_ai_runtime.dart').read_text();assert 'avs.python.bundled' in (adapter/'native_library.dart').read_text() and 'prepareBundledWorkflowHome()' in gui and 'Isolate.run(()=>_compile(home,source,request))' in gui
    assert 'setupBundledWorkflow(context)' in (ROOT/'Flutter/lib/environment_setup.dart').read_text()
    print('[PASS] common settings and workflow compile connection source checks')

# Exercise actual C bridge on this host with the exact mobile dispatcher and
# unchanged legacy evaluator. The host is not a substitute for Android SDK.
if shutil.which('cc') and shutil.which('python3-config'):
    import shlex,base64,zlib
    with tempfile.TemporaryDirectory(prefix='avs263-native-') as tmp:
        d=Path(tmp);test=d/'test.c';test.write_text('''#include <stdio.h>
#include <stdlib.h>
extern char *avs_python_compile_graph(const char *,const char *,const char *);
extern void avs_python_free(char *);
int main(int argc,char **argv){if(argc!=4)return 2;char *r=avs_python_compile_graph(argv[1],argv[2],argv[3]);if(!r)return 3;puts(r);avs_python_free(r);return 0;}
''')
        flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));exe=d/'test'
        # Isolated stdlib from an actual private host; copy just legacy graph
        # into the private stdlib for this local test, never system site-packages.
        a=d/'assets';shutil.copytree(ROOT/'Flutter/assets/embedded_python',a);shutil.copyfile(ROOT/'Flutter/assets/ai_runtime/workflow.py',a/'workflow.py')
        if subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),'--sdk']).returncode==0:
            subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),str(d/'private'),shutil.which('cc'),str(a)],check=True)
            home=d/'private/installed';minor=json.loads((home/'receipt.json').read_text())['minor']
            subprocess.run(['cc','-DAVS_PRIVATE_HOME','-DAVS_PY_MINOR="'+minor+'"',str(ROOT/'Core/embedded_python/bridge.c'),str(test),'-o',str(exe),*flags],check=True)
            def call(req):return json.loads(subprocess.check_output([str(exe),str(home),(a/'mobile_builtin.py').read_text(),json.dumps(req)],text=True))
            graph={'1':{'class_type':'EmptyImage','inputs':{'width':7,'height':3,'batch_size':1,'color':0x102030}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'日本語'}}}
            result=call({'op':'builtin','workflow':graph});assert result['ok'] and result['recipe']['executed'];o=result['recipe']['outputs'][0];assert o['rgb']==0xefdfcf
            data=base64.b64decode(o['png']);i=8;compressed=b''
            while i<len(data):
                size=struct.unpack_from('>I',data,i)[0];kind=data[i+4:i+8];part=data[i+8:i+8+size];assert zlib.crc32(kind+part)&0xffffffff==struct.unpack_from('>I',data,i+8+size)[0]
                if kind==b'IDAT':compressed+=part
                i+=size+12
            assert zlib.decompress(compressed)==(b'\0'+b'\xef\xdf\xcf'*7)*3
            assert not call({'op':'custom_execute','workflow':graph})['ok'];graph['2']['class_type']='KSampler';assert not call({'op':'builtin','workflow':graph})['ok']
            print('[PASS] actual local isolated C ABI / CPython executes Android bundled dispatcher, PNG all pixels/CRC, rejects custom and diffusion')
            from environment298_graph_batch import solid,batch
            reply=call({'op':'builtin','workflow':solid()});assert reply['ok'] and [o['rgb'] for o in reply['recipe']['outputs']]==[0x800080,0x7fff7f]
            source=(a/'workflow.py').read_text()+'\n'+(a/'workflow_extension.py').read_text()
            reply=json.loads(subprocess.check_output([str(exe),str(home),source,json.dumps(dict(workflow=json.dumps(batch()),node='',prompt='',batch=True))],text=True,timeout=30));assert reply['ok'] and len(reply['recipe']['outputs'])==2
            print('[PASS] Android host C ABI: blend graph and batch compile')
            source=(a/'dependency_setup.py').read_text()+'\n'+(a/'mobile_wheels285.py').read_text()
            request={'op':'resolve','requirements':'packaging==25.0','catalog':{},'releases':{}}
            result=json.loads(subprocess.check_output([str(exe),str(home),source,json.dumps(request)],text=True,timeout=30))
            assert result['ok'] and result['recipe']['state']=='metadata' and result['recipe']['name']=='packaging' and result['recipe']['executed'] is False
            print('[PASS] Android-style C ABI executes mobile wheel metadata resolver without network or package imports')
        else:print('[SKIP] matching private CPython SDK unavailable')
