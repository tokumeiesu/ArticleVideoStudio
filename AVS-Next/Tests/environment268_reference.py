"""Native NumPy + unchanged Avalonia custom tensor evaluator: local real NumPy repacked.
No official 2.2.6 download or Windows/macOS execution claims.
"""
import io,base64,hashlib,importlib.metadata,importlib.util,json,pathlib,re,shutil,subprocess,sys,tempfile,zipfile,zlib,struct
ROOT=pathlib.Path(__file__).resolve().parents[1];assets=ROOT/'Flutter/assets/embedded_python'
legacy=ROOT.parent/'Source/Common';source=(assets/'native_numpy.py').read_text();assert "VERSION='2.2.6'" in source
if legacy.exists():
 assert (assets/'avs_dependencies_e11c.py').read_bytes()==(legacy/'avs_dependencies_e11c.py').read_bytes()
 assert 'numpy==2.2.6' in (legacy/'StudioSetupRecovery445.cs').read_text()
print('[PASS] exact legacy numeric/IMAGE contract and fixed version',flush=True)
try:dist=importlib.metadata.distribution('numpy')
except importlib.metadata.PackageNotFoundError:print('[SKIP] local real NumPy fixture unavailable');sys.exit(0)
cc=shutil.which('cc') if sys.platform!='win32' else 'unused'
if not cc or subprocess.run([sys.executable,'-I','-S','-B',str(assets/'install.py'),'--sdk'],capture_output=True).returncode:print('[SKIP] CPython SDK unavailable');sys.exit(0)
spec=importlib.util.spec_from_file_location('avs_install',assets/'install.py');installer=importlib.util.module_from_spec(spec);spec.loader.exec_module(installer)
with tempfile.TemporaryDirectory(prefix='avs268-') as td:
 d=pathlib.Path(td);a=d/'assets';shutil.copytree(assets,a);shutil.copyfile(ROOT/'Flutter/assets/ai_runtime/workflow.py',a/'workflow.py');root=d/'runtime';fixture=d/'fixture.whl'
 version=dist.version;assert re.fullmatch(r'\d+\.\d+\.\d+',version)
 tags=[x[5:] for x in dist.read_text('WHEEL').splitlines() if x.startswith('Tag: ')];triples=[x.split('-') for x in tags];filename='numpy-'+version+'-'+'-'.join('.'.join(dict.fromkeys(t[i] for t in triples)) for i in range(3))+'.whl'
 base=pathlib.Path(dist.locate_file(''));meta='numpy-'+version+'.dist-info'
 with zipfile.ZipFile(fixture,'w',zipfile.ZIP_DEFLATED) as z:
  for name in ('numpy','numpy.libs',meta):
   for p in sorted((base/name).rglob('*')):
    if p.is_file() and '__pycache__' not in p.parts and p.suffix not in ('.pyc','.pyo'):z.write(p,p.relative_to(base).as_posix())
 data=fixture.read_bytes();desc=dict(filename=filename,version=version,sha256=hashlib.sha256(data).hexdigest(),size=len(data),url='https://files.pythonhosted.org/packages/fixture/'+filename)
 metadata=dict(info=dict(name='numpy',version=version),urls=[dict(filename=filename,packagetype='bdist_wheel',yanked=False,size=len(data),digests={'sha256':desc['sha256']},url=desc['url'])])
 # Only the test assets use local NumPy's version and mocked transport.
 (a/'native_numpy.py').write_text(source.replace("VERSION='2.2.6'",f'VERSION={version!r}'))
 transport=a/'dependency_setup.py';transport.write_text(transport.read_text()+f'''\n_fixture_meta={metadata!r}\n_fixture_file=Path({str(fixture)!r})\ndef release(name,version=None):\n    assert name=='numpy' and version=={version!r}\n    if not _fixture_file.exists():raise RuntimeError('unexpected metadata request')\n    return _fixture_meta\ndef fetch(url,limit):\n    assert url=={desc['url']!r}\n    return _fixture_file.read_bytes()\n''')
 fixtures={};catalog={}
 def wheel(name,version,code,requires=()):
  buf=io.BytesIO();meta=f'{name}-{version}.dist-info/'
  with zipfile.ZipFile(buf,'w') as z:
   for n,b in {name+'/__init__.py':code,meta+'METADATA':f'Name: {name}\nVersion: {version}\nRequires-Python: >=3.10\n'+''.join('Requires-Dist: '+r+'\n' for r in requires),meta+'WHEEL':'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n',meta+'RECORD':''}.items():z.writestr(n,b)
  data=buf.getvalue();fname=f'{name}-{version}-py3-none-any.whl';url='https://files.pythonhosted.org/packages/fixture/'+fname;sha=hashlib.sha256(data).hexdigest()
  fixtures[url]=data;f=dict(filename=fname,packagetype='bdist_wheel',yanked=False,size=len(data),digests={'sha256':sha},url=url)
  catalog[(name,version)]=dict(info=dict(name=name,version=version,requires_dist=list(requires),requires_python='>=3.10'),urls=[f])
  return dict(name=name,version=version,filename=fname,sha256=sha)
 helper=wheel('avshelper','1.0','OFFSET=16/255\n')
 code='''import numpy as np
from avshelper import OFFSET
class Shift:
    FUNCTION='run'
    RETURN_TYPES=('IMAGE',)
    @classmethod
    def INPUT_TYPES(cls):return {'required':{'image':('IMAGE',),'bad':('BOOLEAN',)}}
    def run(self,image,bad):
        if bad:return (image.astype(np.float64),)
        return (np.clip(image+np.float32(OFFSET),0,1),)
NODE_CLASS_MAPPINGS={'FixtureShift':Shift}
'''
 node=wheel('avsnode','1.0',code,('numpy>=2.0','avshelper>=1'))
 wheel('avsnode','2.0',code,('numpy>=99','avshelper>=1'))
 for name in ('avsnode','avshelper'):
  catalog[(name,None)]=dict(info=dict(name=name),releases={v:r['urls'] for (n,v),r in list(catalog.items()) if n==name and v is not None})
 with transport.open('a') as f:f.write(f"\n_numpy_release=release\n_numpy_fetch=fetch\n_catalog={catalog!r}\n_files={fixtures!r}\ndef release(name,version=None):\n    return _numpy_release(name,version) if name=='numpy' else _catalog[(name,version)]\ndef fetch(url,limit):\n    return _files[url] if url in _files else _numpy_fetch(url,limit)\n")
 subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),str(root),cc,str(a)],check=True)
 home=root/'installed';cache=root/'native-numpy-v1'
 def run(req):
  with tempfile.TemporaryDirectory(dir=d,prefix='job-') as job:
   p=subprocess.run(installer.host_command(home,'execution'),input=json.dumps(req),text=True,encoding='utf8',env=installer.host_environment(),cwd=job,capture_output=True,timeout=180,check=True)
   return json.loads(p.stdout)
 plan=run({'op':'numpy_plan'});assert plan['ok'] and plan['descriptor']==desc and not plan['cached'],plan
 assert not run({'op':'numpy_install','descriptor':desc})['ok'];assert not run({'op':'numpy_install','descriptor':dict(desc,sha256='f'*64),'approved':True})['ok'];print('[PASS] ABI selection, descriptor integrity and execution approval',flush=True)
 fixture.write_bytes(data[:-1]+bytes([data[-1]^1]));assert not run({'op':'numpy_install','descriptor':desc,'approved':True})['ok'] and not (cache/'receipt.json').exists();fixture.write_bytes(data);print('[PASS] hash failure does not publish environment',flush=True)
 result=run({'op':'numpy_install','descriptor':desc,'approved':True});assert result['ok'] and result['installed'] and result['numeric']['matrix']==[[19.,22.],[43.,50.]] and result['tensor']['passed'],result
 print('[PASS] real native NumPy',version,'matrix, solve and float32 tensor trial in private CPython',flush=True)
 fixture.unlink();assert run({'op':'numpy_plan'})['cached'];assert run({'op':'numpy_install','descriptor':desc,'approved':True})['ok'];print('[PASS] offline reuse with actual import/compute',flush=True)
 graph={'1':{'class_type':'EmptyImage','inputs':{'width':7,'height':3,'batch_size':1,'color':0x102030}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'fixture'}}}
 r=run({'op':'numpy_graph','descriptor':desc,'approved':True,'workflow':graph});assert r['ok'] and r['tensor_backend']=='numpy' and r['comfy_tensor_nodes_verified'] and not r['pytorch_verified'],r
 png=base64.b64decode(r['outputs'][0]['png']);offset=8;parts=[]
 while offset<len(png):
  n=struct.unpack_from('>I',png,offset)[0];kind=png[offset+4:offset+8];chunk=png[offset+8:offset+8+n];assert zlib.crc32(kind+chunk)&0xffffffff==struct.unpack_from('>I',png,offset+8+n)[0]
  if kind==b'IDAT':parts.append(chunk)
  offset+=n+12
 assert zlib.decompress(b''.join(parts))==(b'\0'+bytes.fromhex('efdfcf')*7)*3
 graph['1']['inputs']['width']=1025;assert not run({'op':'numpy_graph','descriptor':desc,'approved':True,'workflow':graph})['ok'];print('[PASS] IMAGE graph actual PNG pixels/CRC, dimensions limit',flush=True)
 # Resolve a NumPy-dependent pure wheel, backtracking from incompatible 2.0.
 def custom(op,**kwargs):return run(dict(op=op,descriptor=desc,**kwargs))
 assert not custom('numpy_wheels_plan',requirements='avsnode\nnumpy>=99')['ok']
 plan=custom('numpy_wheels_plan',requirements='avsnode\nnumpy>=2.0');assert plan['ok'] and not plan['executed'],plan
 lock=plan['lock'];assert lock['packages']==[helper,node],lock
 assert custom('numpy_wheels_acquire',lock=lock)['validated']
 assert custom('numpy_wheels_verify')['lock']==lock
 plan=custom('numpy_import_plan',module='avsnode');assert plan['ok'] and not plan['executed'] and plan['lock']==lock
 assert not custom('numpy_import_check',module='avsnode',lock=lock)['ok']
 assert custom('numpy_import_check',module='avsnode',lock=lock,approved=True)['execution_verified']
 assert not custom('numpy_import_check',module='numpy',lock=lock,approved=True)['ok']
 print('[PASS] NumPy-dependent module actual import; metadata-only plan and explicit approval',flush=True)
 assert not run({'op':'verify'})['ok'];print('[PASS] external NumPy dependency, incompatible release backtracking, independent cache',flush=True)
 # Same old evaluator, real native array passed to a custom node and back.
 graph['1']['inputs']['width']=7;graph['2']={'class_type':'FixtureShift','inputs':{'image':['1',0],'bad':False}}
 plan=custom('numpy_custom_plan',module='avsnode',workflow=graph);assert plan['ok'] and not plan['executed'] and plan['lock']==lock,plan
 assert not custom('numpy_custom_execute',module='avsnode',workflow=graph,lock=lock)['ok']
 assert not custom('numpy_custom_execute',module='avsnode',workflow=graph,lock=dict(lock,packages=[node]),approved=True)['ok']
 r=custom('numpy_custom_execute',module='avsnode',workflow=graph,lock=lock,approved=True);assert r['ok'] and r['executed'] and r['tensor_backend']=='numpy' and not r['pytorch_verified'],r
 png=base64.b64decode(r['outputs'][0]['png']);offset=8;parts=[]
 while offset<len(png):
  n=struct.unpack_from('>I',png,offset)[0];kind=png[offset+4:offset+8];chunk=png[offset+8:offset+8+n];assert zlib.crc32(kind+chunk)&0xffffffff==struct.unpack_from('>I',png,offset+8+n)[0]
  if kind==b'IDAT':parts.append(chunk)
  offset+=n+12
 assert zlib.decompress(b''.join(parts))==(b'\0'+bytes.fromhex('203040')*7)*3
 print('[PASS] unchanged legacy custom evaluator with real NumPy IMAGE input/output, all PNG pixels and CRC',flush=True)
 graph['2']['inputs']['bad']=True;assert not custom('numpy_custom_execute',module='avsnode',workflow=graph,lock=lock,approved=True)['ok'];graph['2']['inputs']['bad']=False
 wheel_cache=root/'numpy-wheel-cache-v1'/desc['sha256'];(wheel_cache/(helper['sha256']+'.whl')).write_bytes(b'changed')
 assert not custom('numpy_custom_execute',module='avsnode',workflow=graph,lock=lock,approved=True)['ok'];assert not custom('numpy_wheels_verify')['ok']
 assert custom('numpy_wheels_acquire',lock=lock)['validated'];assert custom('numpy_custom_execute',module='avsnode',workflow=graph,lock=lock,approved=True)['ok']
 print('[PASS] dtype mismatch, missing approval, changed lock, tamper rejection and dependency repair',flush=True)
 (cache/(desc['sha256']+'.whl')).write_bytes(b'altered');assert not run({'op':'numpy_status'})['ok'];assert not run({'op':'numpy_graph','descriptor':desc,'approved':True,'workflow':graph})['ok'];assert json.loads((cache/'receipt.json').read_text())==desc
 print('[PASS] altered archive rejected; prior receipt preserved',flush=True)
