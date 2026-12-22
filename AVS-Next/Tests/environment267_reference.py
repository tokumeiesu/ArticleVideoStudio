"""Native NumPy lifecycle: local real NumPy repacked as a test wheel.
No official 2.2.6 download or Windows/macOS execution claims.
"""
import base64,hashlib,importlib.metadata,importlib.util,json,pathlib,re,shutil,subprocess,sys,tempfile,zipfile,zlib,struct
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
with tempfile.TemporaryDirectory(prefix='avs267-') as td:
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
 # Next307: execute a nonconstant selected-image DAG through the actual private worker.
 from environment306_pixel_graph import request,pixels
 selected=request();selected_req=dict(op='numpy_pixel_graph',workflow=selected['workflow'],images=selected['images'],approved=True,descriptor=desc)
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
 graph['1']['inputs']['width']=1025;assert not run({'op':'numpy_graph','descriptor':desc,'approved':True,'workflow':graph})['ok'];print('[PASS] IMAGE graph actual PNG pixels/CRC, dimensions limit',flush=True)
 (cache/(desc['sha256']+'.whl')).write_bytes(b'altered');assert not run({'op':'numpy_status'})['ok'];assert not run({'op':'numpy_graph','descriptor':desc,'approved':True,'workflow':graph})['ok'];assert json.loads((cache/'receipt.json').read_text())==desc
 print('[PASS] altered archive rejected; prior receipt preserved',flush=True)
