"""Real CPU PyTorch private host test with locally repacked wheels.
Official HTTP/index transport is simulated; no upstream download is claimed.
"""
import io,ast,base64,hashlib,importlib.metadata as md,importlib.util,json,pathlib,shutil,struct,subprocess,sys,tempfile,zipfile,zlib
ROOT=pathlib.Path(__file__).resolve().parents[1];assets=ROOT/'Flutter/assets/embedded_python';legacy=ROOT.parent/'Source/Common'
if legacy.exists():
 for n in ('avs_dependencies_e11c.py','avs_graph_e11c4c.py'):assert ((assets/n).read_bytes().split(b'\n\n# Next298:',1)[0] if n=='avs_graph_e11c4c.py' else (assets/n).read_bytes())==(legacy/n).read_bytes()
source=(assets/'native_torch.py').read_text();pins=next(ast.literal_eval(x.value) for x in ast.parse(source).body if isinstance(x,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='PINS' for t in x.targets))
print('[PASS] unchanged legacy tensor probe, metadata closure and IMAGE contract',flush=True)
try:distributions={n:md.distribution(n) for n in pins}
except md.PackageNotFoundError:print('[SKIP] actual CPU PyTorch bundle unavailable');sys.exit(0)
if sys.platform!='linux' or any(d.version!=pins[n] for n,d in distributions.items()) or sys.version_info[:2] not in ((3,11),(3,12),(3,13)) or not shutil.which('cc'):print('[SKIP] exact local CPU PyTorch fixture unavailable');sys.exit(0)
spec=importlib.util.spec_from_file_location('avs_install',assets/'install.py');installer=importlib.util.module_from_spec(spec);spec.loader.exec_module(installer)
with tempfile.TemporaryDirectory(prefix='avs270-') as td:
 d=pathlib.Path(td);a=d/'assets';shutil.copytree(assets,a);shutil.copyfile(ROOT/'Flutter/assets/ai_runtime/workflow.py',a/'workflow.py');root=d/'runtime';fixture=d/'wheels';fixture.mkdir();catalog={};paths={};lock={'schema':1,'abi':'linux-x64-cp%d%d'%sys.version_info[:2],'packages':[]}
 for n,dist in distributions.items():
  tags=[l[5:] for l in dist.read_text('WHEEL').splitlines() if l.startswith('Tag: ')];triples=[x.split('-') for x in tags];filename=n.replace('-','_')+'-'+dist.version+'-'+'-'.join('.'.join(dict.fromkeys(t[i] for t in triples)) for i in range(3))+'.whl'
  p=fixture/filename
  with zipfile.ZipFile(p,'w',zipfile.ZIP_STORED) as z:
   for file in dist.files:
    if '..' in file.parts or '__pycache__' in file.parts or file.suffix in ('.pyc','.pyo'):continue
    path=dist.locate_file(file)
    if path.is_file():z.write(path,str(file))
  address=('https://download.pytorch.org/whl/cpu/' if n=='torch' else 'https://files.pythonhosted.org/packages/fixture/')+filename.replace('+','%2B');desc=dict(name=n,version=dist.version,filename=filename,sha256=installer.digest(p),url=address);lock['packages'].append(desc);paths[address]=str(p)
  catalog[n]=dict(info=dict(name=n,version=dist.version),urls=[dict(filename=filename,packagetype='bdist_wheel',yanked=False,size=p.stat().st_size,digests={'sha256':desc['sha256']},url=address)])
 # Small pure wheels exercise the unchanged legacy resolver and evaluator.
 custom_catalog={};custom_files={}
 def wheel(name,version,code,requires=()):
  buf=io.BytesIO();meta=f'{name}-{version}.dist-info/'
  with zipfile.ZipFile(buf,'w') as z:
   for n,b in {name+'/__init__.py':code,meta+'METADATA':f'Name: {name}\nVersion: {version}\nRequires-Python: >=3.11\n'+''.join('Requires-Dist: '+r+'\n' for r in requires),meta+'WHEEL':'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n',meta+'RECORD':''}.items():z.writestr(n,b)
  data=buf.getvalue();fname=f'{name}-{version}-py3-none-any.whl';url='https://files.pythonhosted.org/packages/fixture/'+fname;sha=hashlib.sha256(data).hexdigest()
  custom_files[url]=data;f=dict(filename=fname,packagetype='bdist_wheel',yanked=False,size=len(data),digests={'sha256':sha},url=url)
  custom_catalog[(name,version)]=dict(info=dict(name=name,version=version,requires_dist=list(requires),requires_python='>=3.11'),urls=[f]);return dict(name=name,version=version,filename=fname,sha256=sha)
 helper=wheel('avshelper','1.0','OFFSET=16/255\n')
 code="""import torch
from avshelper import OFFSET
class Shift:
    FUNCTION='run'
    RETURN_TYPES=('IMAGE',)
    @classmethod
    def INPUT_TYPES(cls):return {'required':{'image':('IMAGE',),'bad':('BOOLEAN',)}}
    def run(self,image,bad):
        if bad:return (image.double(),)
        return (torch.clamp(image+OFFSET,0,1),)
NODE_CLASS_MAPPINGS={'FixtureShift':Shift}
"""
 node=wheel('avsnode','1.0',code,('torch>=2.0','avshelper>=1'))
 wheel('avsnode','2.0',code,('torch>=99','avshelper>=1'))
 for name in ('avsnode','avshelper'):
  custom_catalog[(name,None)]=dict(info=dict(name=name),releases={v:r['urls'] for (n,v),r in list(custom_catalog.items()) if n==name and v is not None})
 # Inject only HTTPS transport into copied test assets; production logic unchanged.
 torch=lock['packages'][0];index=f'<a href="{torch["url"]}#sha256={torch["sha256"]}">cpu</a>'.encode()
 with (a/'native_torch.py').open('a') as f:f.write(f'''\n_fixture_paths={paths!r}\n_fixture_index={index!r}\nclass _FixtureResponse:\n    status=200\n    def __init__(self,path):self.f=Path(path).open('rb');self.headers={{'Content-Length':str(Path(path).stat().st_size)}}\n    def read(self,n):return self.f.read(n)\n    def __enter__(self):return self\n    def __exit__(self,*args):self.f.close()\ndef response(address,filename=None):return _FixtureResponse(_fixture_paths[address])\ndef index_bytes():return _fixture_index\n''')
 with (a/'dependency_setup.py').open('a') as f:f.write(f'\n_fixture_catalog={catalog!r}\n_custom_catalog={custom_catalog!r}\n_custom_files={custom_files!r}\ndef release(name,version=None):return _custom_catalog[(name,version)] if (name,version) in _custom_catalog else _fixture_catalog[name]\ndef fetch(url,limit):return _custom_files[url]\n')
 subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),str(root),shutil.which('cc'),str(a)],check=True)
 home=root/'installed';cache=root/'native-torch-v1'
 def run(req):
  with tempfile.TemporaryDirectory(dir=d,prefix='job-') as job:
   p=subprocess.run(installer.host_command(home,'execution'),input=json.dumps(req),text=True,encoding='utf8',env=installer.host_environment(),cwd=job,capture_output=True,timeout=600,check=True)
   try:return json.loads(p.stdout)
   except Exception:raise RuntimeError(p.stdout[-2000:]+p.stderr[-4000:])
 result=run({'op':'torch_plan'});assert result['ok'] and result['lock']==lock and not result['cached'],result
 assert not run({'op':'torch_install','lock':lock})['ok'];print('[PASS] fixed wheel ABI/official metadata and explicit approval',flush=True)
 bad=json.loads(json.dumps(lock));bad['packages'][0]['url']='https://example.org/'+torch['filename'];assert not run({'op':'torch_install','lock':bad,'approved':True})['ok']
 bad=json.loads(json.dumps(lock));bad['packages'][0]['sha256']='f'*64;assert not run({'op':'torch_install','lock':bad,'approved':True})['ok'];assert not (cache/'installed').exists()
 print('[PASS] unapproved URL and altered metadata rejected without registration',flush=True)
 result=run({'op':'torch_install','lock':lock,'approved':True});assert result['ok'] and result['installed'] and result['tensor']['pytorch_verified'] and result['tensor']['passed'],result
 print('[PASS] actual PyTorch CPU 2.10.0+cpu, locked ten-package closure and legacy tensor probe in private CPython',flush=True)
 shutil.rmtree(fixture);assert run({'op':'torch_plan'})['cached'];assert run({'op':'torch_install','lock':lock,'approved':True})['ok'];print('[PASS] offline reuse and actual numerical probe',flush=True)
 graph={'1':{'class_type':'EmptyImage','inputs':{'width':7,'height':3,'batch_size':1,'color':0x102030}},'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'fixture'}}}
 req=dict(op='torch_graph',lock=lock,approved=True,workflow=graph);r=run(req);assert r['ok'] and r['tensor_backend']=='torch' and r['comfy_tensor_nodes_verified'] and r['pytorch_verified'],r
 png=base64.b64decode(r['outputs'][0]['png']);offset=8;parts=[]
 while offset<len(png):
  n=struct.unpack_from('>I',png,offset)[0];kind=png[offset+4:offset+8];chunk=png[offset+8:offset+8+n];assert zlib.crc32(kind+chunk)&0xffffffff==struct.unpack_from('>I',png,offset+8+n)[0]
  if kind==b'IDAT':parts.append(chunk)
  offset+=n+12
 assert zlib.decompress(b''.join(parts))==(b'\0'+bytes.fromhex('efdfcf')*7)*3
 print('[PASS] actual torch float32 IMAGE graph and PNG pixel/CRC',flush=True)
 graph['1']['inputs']['width']=1025;assert not run(req)['ok'];graph['1']['inputs']['width']=7
 p=cache/'installed/site/torch/__init__.py';original=p.read_bytes();p.write_bytes(original+b'\n# altered');assert not run(req)['ok'];p.write_bytes(original)
 assert not run(dict(req,approved=False))['ok'];print('[PASS] dimensions, altered runtime and unapproved graph rejected',flush=True)

 def custom(op,**kwargs):return run(dict(op=op,descriptor=lock,**kwargs))
 assert not custom('torch_wheels_plan',requirements='avsnode\ntorch>=99')['ok']
 plan=custom('torch_wheels_plan',requirements='avsnode\ntorch>=2.0');assert plan['ok'] and not plan['executed'],plan
 wheels=plan['lock'];assert wheels['packages']==[helper,node],wheels
 assert custom('torch_wheels_acquire',lock=wheels)['validated']
 assert custom('torch_wheels_verify')['lock']==wheels and not run({'op':'verify'})['ok']
 print('[PASS] PyTorch external dependency, incompatible version backtracking and separate cache',flush=True)
 plan=custom('torch_import_plan',module='avsnode');assert plan['ok'] and not plan['executed']
 assert not custom('torch_import_check',module='avsnode',lock=wheels)['ok']
 assert custom('torch_import_check',module='avsnode',lock=wheels,approved=True)['execution_verified']
 assert not custom('torch_import_check',module='torch',lock=wheels,approved=True)['ok']
 graph['2']={'class_type':'FixtureShift','inputs':{'image':['1',0],'bad':False}}
 plan=custom('torch_custom_plan',module='avsnode',workflow=graph);assert plan['ok'] and not plan['executed'] and plan['lock']==wheels,plan
 assert not custom('torch_custom_execute',module='avsnode',workflow=graph,lock=wheels)['ok']
 assert not custom('torch_custom_execute',module='avsnode',workflow=graph,lock=dict(wheels,packages=[node]),approved=True)['ok']
 r=custom('torch_custom_execute',module='avsnode',workflow=graph,lock=wheels,approved=True);assert r['ok'] and r['executed'] and r['tensor_backend']=='torch' and r['pytorch_verified'],r
 png=base64.b64decode(r['outputs'][0]['png']);offset=8;parts=[]
 while offset<len(png):
  n=struct.unpack_from('>I',png,offset)[0];kind=png[offset+4:offset+8];chunk=png[offset+8:offset+8+n];assert zlib.crc32(kind+chunk)&0xffffffff==struct.unpack_from('>I',png,offset+8+n)[0]
  if kind==b'IDAT':parts.append(chunk)
  offset+=n+12
 assert zlib.decompress(b''.join(parts))==(b'\0'+bytes.fromhex('203040')*7)*3
 print('[PASS] actual torch custom IMAGE node and PNG pixel/CRC, approved import',flush=True)
 graph['2']['inputs']['bad']=True;assert not custom('torch_custom_execute',module='avsnode',workflow=graph,lock=wheels,approved=True)['ok'];graph['2']['inputs']['bad']=False
 key=hashlib.sha256(json.dumps(lock,sort_keys=True,separators=(',',':')).encode()).hexdigest();wc=root/'torch-wheel-cache-v1'/key;(wc/(helper['sha256']+'.whl')).write_bytes(b'altered')
 assert not custom('torch_wheels_verify')['ok'];assert not custom('torch_custom_execute',module='avsnode',workflow=graph,lock=wheels,approved=True)['ok']
 assert custom('torch_wheels_acquire',lock=wheels)['validated'];assert custom('torch_custom_execute',module='avsnode',workflow=graph,lock=wheels,approved=True)['ok']
 print('[PASS] dtype and approval rejection, tamper detection and repair',flush=True)
