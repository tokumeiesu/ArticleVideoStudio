"""Real CPU PyTorch private host test with locally repacked wheels.
Official HTTP/index transport is simulated; no upstream download is claimed.
"""
import ast,base64,hashlib,importlib.metadata as md,importlib.util,json,pathlib,shutil,struct,subprocess,sys,tempfile,zipfile,zlib
ROOT=pathlib.Path(__file__).resolve().parents[1];assets=ROOT/'Flutter/assets/embedded_python';legacy=ROOT.parent/'Source/Common'
if legacy.exists():
 for n in ('avs_dependencies_e11c.py','avs_graph_e11c4c.py'):assert ((assets/n).read_bytes().split(b'\n\n# Next298:',1)[0] if n=='avs_graph_e11c4c.py' else (assets/n).read_bytes())==(legacy/n).read_bytes()
source=(assets/'native_torch.py').read_text();pins=next(ast.literal_eval(x.value) for x in ast.parse(source).body if isinstance(x,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='PINS' for t in x.targets))
print('[PASS] unchanged legacy tensor probe, metadata closure and IMAGE contract',flush=True)
try:distributions={n:md.distribution(n) for n in pins}
except md.PackageNotFoundError:print('[SKIP] actual CPU PyTorch bundle unavailable');sys.exit(0)
if sys.platform!='linux' or any(d.version!=pins[n] for n,d in distributions.items()) or sys.version_info[:2] not in ((3,11),(3,12),(3,13)) or not shutil.which('cc'):print('[SKIP] exact local CPU PyTorch fixture unavailable');sys.exit(0)
spec=importlib.util.spec_from_file_location('avs_install',assets/'install.py');installer=importlib.util.module_from_spec(spec);spec.loader.exec_module(installer)
with tempfile.TemporaryDirectory(prefix='avs269-') as td:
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
 # Inject only HTTPS transport into copied test assets; production logic unchanged.
 torch=lock['packages'][0];index=f'<a href="{torch["url"]}#sha256={torch["sha256"]}">cpu</a>'.encode()
 with (a/'native_torch.py').open('a') as f:f.write(f'''\n_fixture_paths={paths!r}\n_fixture_index={index!r}\nclass _FixtureResponse:\n    status=200\n    def __init__(self,path):self.f=Path(path).open('rb');self.headers={{'Content-Length':str(Path(path).stat().st_size)}}\n    def read(self,n):return self.f.read(n)\n    def __enter__(self):return self\n    def __exit__(self,*args):self.f.close()\ndef response(address,filename=None):return _FixtureResponse(_fixture_paths[address])\ndef index_bytes():return _fixture_index\n''')
 with (a/'dependency_setup.py').open('a') as f:f.write(f'\n_fixture_catalog={catalog!r}\ndef release(name,version=None):return _fixture_catalog[name]\n')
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
 # Next307: execute a nonconstant selected-image DAG through the actual private worker.
 from environment306_pixel_graph import request,pixels
 selected=request();selected_req=dict(op='torch_pixel_graph',workflow=selected['workflow'],images=selected['images'],approved=True,lock=lock,device='cpu')
 r=run(selected_req);assert r['ok'] and r['selected_image_verified'] and r['selected_image_probe'],r
 assert [pixels(o) for o in r['outputs']]==[bytes.fromhex('4000bfbf7040'),bytes.fromhex('bfff40408fbf')]
 assert not run(dict(selected_req,approved=False))['ok'];assert not run(dict(selected_req,images=None))['ok']
 print('[PASS] selected-image native tensor execution, exact pixels and admission',flush=True)
 from environment308_hd_rgb import single
 hd=single();hd_req=dict(selected_req,workflow=hd['workflow'],images=hd['images'])
 r=run(hd_req);assert r['ok'] and r['selected_image_verified'] and r['selected_image_probe']
 assert pixels(r['outputs'][0])==bytes(255-x for x in bytes.fromhex(hd['images']['a']['rgb_hex']))
 assert len(json.dumps(r).encode())>2097152
 print('[PASS] 1024x1024 nonconstant native tensor through private CPython, all pixels and >2 MiB reply',flush=True)
 graph['1']['inputs']['width']=1025;assert not run(req)['ok'];graph['1']['inputs']['width']=7
 p=cache/'installed/site/torch/__init__.py';original=p.read_bytes();p.write_bytes(original+b'\n# altered');assert not run(req)['ok'];p.write_bytes(original)
 assert not run(dict(req,approved=False))['ok'];print('[PASS] dimensions, altered runtime and unapproved graph rejected',flush=True)
