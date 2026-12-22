"""Actual private CPython and unchanged Avalonia evaluator, approved fixture wheels only."""
import base64,hashlib,importlib.util,io,json,pathlib,shutil,struct,subprocess,sys,tempfile,zipfile,zlib
ROOT=pathlib.Path(__file__).resolve().parents[1];assets=ROOT/'Flutter/assets/embedded_python'
spec=importlib.util.spec_from_file_location('avs_install',assets/'install.py');installer=importlib.util.module_from_spec(spec);spec.loader.exec_module(installer)
cc='unused' if sys.platform=='win32' else shutil.which('cc')
if sys.platform not in ('linux','darwin','win32') or not cc or subprocess.run([sys.executable,'-I','-S','-B',str(assets/'install.py'),'--sdk']).returncode!=0:
 print('[SKIP] matching desktop SDK unavailable');sys.exit(0)
with tempfile.TemporaryDirectory(prefix='avs261-') as td:
 d=pathlib.Path(td);a=d/'assets';shutil.copytree(assets,a);shutil.copyfile(ROOT/'Flutter/assets/ai_runtime/workflow.py',a/'workflow.py');root=d/'runtime';cache=root/'pure-wheel-cache-v1';cache.mkdir(parents=True)
 def wheel(name,source,requires=''):
  buf=io.BytesIO();meta=f'{name}-1.0.dist-info/'
  with zipfile.ZipFile(buf,'w') as z:
   for n,b in {name+'/__init__.py':source,meta+'METADATA':f'Name: {name}\nVersion: 1.0\nRequires-Python: >=3.10\n'+requires,meta+'WHEEL':'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n',meta+'RECORD':''}.items():z.writestr(n,b)
  data=buf.getvalue();sha=hashlib.sha256(data).hexdigest();(cache/(sha+'.whl')).write_bytes(data);return dict(name=name,version='1.0',filename=f'{name}-1.0-py3-none-any.whl',sha256=sha)
 helper=wheel('avshelper','COLOR=0x102030\n');node=wheel('avsnode','''from avshelper import COLOR
print('fixture import diagnostic')
class MakeColor:
    FUNCTION='run'
    RETURN_TYPES=('INT',)
    @classmethod
    def INPUT_TYPES(cls):return {'required':{}}
    def run(self):return (COLOR,)
NODE_CLASS_MAPPINGS={'FixtureColor':MakeColor}
''','Requires-Dist: avshelper>=1\n')
 lock=dict(schema=1,target='desktop-py3',packages=[helper,node]);(cache/'lock.json').write_text(json.dumps(lock))
 subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),str(root),cc,str(a)],check=True)
 home=root/'installed';host=home/'avs-python-host'
 def run(req,mode='execution'):
  p=subprocess.run(installer.host_command(home,mode),input=json.dumps(req),text=True,encoding='utf-8',env=installer.host_environment(),capture_output=True,timeout=30,check=True);return json.loads(p.stdout)
 def image(color):return {'class_type':'EmptyImage','inputs':{'width':7,'height':3,'batch_size':1,'color':color}}
 def graph(color):return {'1':image(color),'2':{'class_type':'ImageInvert','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'fixture'}}}
 def check_png(result,color):
  assert result['ok'] and result['executed'] and len(result['outputs'])==1,result
  out=result['outputs'][0];assert (out['width'],out['height'],out['rgb'])==(7,3,color)
  raw=base64.b64decode(out['png']);assert raw[:8]==b'\x89PNG\r\n\x1a\n';offset=8;parts=[]
  while offset<len(raw):
   n=struct.unpack_from('>I',raw,offset)[0];kind=raw[offset+4:offset+8];data=raw[offset+8:offset+8+n];assert zlib.crc32(kind+data)&0xffffffff==struct.unpack_from('>I',raw,offset+8+n)[0]
   if kind==b'IDAT':parts.append(data)
   offset+=12+n
  assert zlib.decompress(b''.join(parts))==(b'\0'+color.to_bytes(3,'big')*7)*3
 check_png(run({'op':'builtin','workflow':graph(0x102030)}),0xefdfcf)
 print('[PASS] actual Avalonia builtin graph; PNG CRC/dimensions/pixels verified')
 bad=graph(0);bad['1']['class_type']='KSampler';assert not run({'op':'builtin','workflow':bad})['ok'];print('[PASS] unsupported inference node rejected')
 plan=run({'op':'import_plan','module':'avsnode'});assert plan['ok'] and not plan['executed'] and plan['lock']==lock
 assert not run({'op':'import_check','module':'avsnode','lock':lock})['ok'];assert not run({'op':'import_check','module':'json','lock':lock,'approved':True})['ok']
 assert run({'op':'import_check','module':'avsnode','lock':lock,'approved':True})['execution_verified'];print('[PASS] actual import with transitive dependency and explicit approval; runtime module blocked')
 custom=graph(['4',0]);custom['4']={'class_type':'FixtureColor','inputs':{}}
 req={'workflow':custom,'module':'avsnode'};plan=run(dict(req,op='custom_plan'));assert plan['ok'] and not plan['executed'] and plan['lock']==lock
 assert not run(dict(req,op='custom_execute',lock=lock))['ok'];assert not run(dict(req,op='custom_execute',approved=True,lock=dict(lock,packages=[node])))['ok']
 check_png(run(dict(req,op='custom_execute',approved=True,lock=lock)),0xefdfcf)
 print('[PASS] actual unchanged Avalonia custom node execution, transitive import and PNG output')
 (cache/(helper['sha256']+'.whl')).write_bytes(b'altered');assert not run(dict(req,op='custom_execute',approved=True,lock=lock))['ok'];assert not run({'op':'import_check','module':'avsnode','lock':lock,'approved':True})['ok']
 assert run({'op':'builtin','workflow':graph(0)})['ok'];print('[PASS] altered dependency rejected; builtin graph independent of wheel cache')
 assert run({},'probe')['ok'];print('[PASS] clean per-job interpreter after package execution')
