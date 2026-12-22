"""Actual wheel resolver/cache implementation with offline PyPI fixtures and real private CPython verification."""
import hashlib,io,json,pathlib,shutil,subprocess,sys,tempfile,zipfile
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];assets=ROOT/'Flutter/assets/embedded_python'
with tempfile.TemporaryDirectory(prefix='avs260-') as td:
 d=pathlib.Path(td);a=d/'assets';shutil.copytree(assets,a);shutil.copyfile(ROOT/'Flutter/assets/ai_runtime/workflow.py',a/'workflow.py')
 with zipfile.ZipFile(a/'Packaging-E11c-25.0.zip') as z:z.extractall(d/'vendor')
 sys.path[:0]=[str(a),str(d/'vendor')]
 import dependency_setup as w
 def wheel(name,requires='',module=None,bad=None):
  f=name+'-1.0-py3-none-any.whl';buf=io.BytesIO();base=name+'-1.0.dist-info/'
  with zipfile.ZipFile(buf,'w') as z:
   for n,b in { (module or name)+'/__init__.py':'raise RuntimeError("never execute")',base+'METADATA':f'Name: {name}\nVersion: 1.0\nRequires-Python: >=3.10\n'+requires,base+'WHEEL':'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n',base+'RECORD':''}.items():z.writestr(n,b)
   if bad:z.writestr(bad,'unsafe')
  raw=buf.getvalue();sha=hashlib.sha256(raw).hexdigest();return dict(name=name,version='1.0',filename=f,sha256=sha),raw
 files=dict([('avsnode',wheel('avsnode','Requires-Dist: avshelper>=1\n')),('avshelper',wheel('avshelper'))]);catalog={}
 for n,(p,b) in files.items():
  f=dict(filename=p['filename'],size=len(b),yanked=False,packagetype='bdist_wheel',digests={'sha256':p['sha256']},requires_python='>=3.10',url='https://files.pythonhosted.org/packages/test/'+p['filename'])
  catalog[n]=dict(info=dict(name=n,version='1.0',requires_dist=['avshelper>=1'] if n=='avsnode' else [],requires_python='>=3.10'),releases={'1.0':[f]},urls=[f])
 calls=[]
 def fetch(url,limit):
  calls.append(url)
  if url.startswith('https://pypi.org/pypi/'):return json.dumps(catalog[url.split('/')[4]]).encode()
  for p,b in files.values():
   if url.endswith('/'+p['filename']):return b
  raise AssertionError(url)
 cache=d/'runtime/pure-wheel-cache-v1'
 with patch.object(w,'fetch',fetch):
  lock=w.discover_online(['avsnode>=1']);assert len(lock['packages'])==2
  assert w.acquire(lock,cache)['edges']=={'avshelper':[],'avsnode':['avshelper']};assert len(calls)==8,calls
 print('[PASS] real resolver + fixed PyPI metadata transport + 2-wheel transitive acquisition (mock HTTP)')
 with patch.object(w,'fetch',side_effect=AssertionError('offline')):assert w.acquire(lock,cache)['validated']
 print('[PASS] offline reuse, no package import or pip')
 saved=(cache/'lock.json').read_bytes()
 bad_lock=dict(lock,packages=[files['avsnode'][0]])
 try:w.acquire(bad_lock,cache)
 except ValueError:pass
 else:raise AssertionError('missing dependency accepted')
 assert (cache/'lock.json').read_bytes()==saved
 print('[PASS] failed closure preserves prior lock')
 # A changed artifact or unapproved download URL must never replace the active lock.
 candidate,blob=wheel('downloadbad');f=dict(filename=candidate['filename'],size=len(blob),yanked=False,packagetype='bdist_wheel',digests={'sha256':candidate['sha256']},url='https://evil.invalid/packages/'+candidate['filename']);catalog['downloadbad']=dict(info=dict(name='downloadbad',version='1.0'),urls=[f])
 for kind in ('url','hash','yanked'):
  f['url']='https://evil.invalid/packages/'+candidate['filename'] if kind=='url' else 'https://files.pythonhosted.org/packages/test/'+candidate['filename'];f['yanked']=kind=='yanked'
  def badfetch(url,limit):return json.dumps(catalog['downloadbad']).encode() if url.startswith('https://pypi.org/') else b'x'*len(blob)
  with patch.object(w,'fetch',badfetch):
   try:w.acquire(dict(lock,packages=[candidate]),cache)
   except ValueError:pass
   else:raise AssertionError(kind)
  assert (cache/'lock.json').read_bytes()==saved
 print('[PASS] unapproved URL, corrupt download, withdrawn wheel rejected')

 for name,module,bad in [('unsafe',None,'../bad'),('native',None,'native.so'),('startup',None,'x.pth'),('shadow','json',None)]:
  p,b=wheel(name,module=module,bad=bad);(cache/(p['sha256']+'.whl')).write_bytes(b)
  try:w.check_bundle(dict(lock,packages=[p]),cache)
  except ValueError:pass
  else:raise AssertionError(name)
 print('[PASS] unsafe path, native/startup content and stdlib shadow rejection')
 assert json.loads(w.dispatch('{"op":"invalid"}'))['ok'] is False and 'avsnode' not in sys.modules and 'avshelper' not in sys.modules
 # Native host in same real runtime as setup. Verify the bundle without network.
 if sys.platform=='linux' and shutil.which('cc') and subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),'--sdk']).returncode==0:
  subprocess.run([sys.executable,'-I','-S','-B',str(a/'install.py'),str(d/'runtime'),shutil.which('cc'),str(a)],check=True)
  home=d/'runtime/installed';host=home/'avs-python-host'
  def verify():return json.loads(subprocess.check_output([str(host),str(home),'dependencies'],input='{"op":"verify"}',text=True,timeout=30))
  assert verify()['validated'];print('[PASS] actual embedded CPython wheel-bundle verification')
  p=files['avshelper'][0];(cache/(p['sha256']+'.whl')).write_bytes(b'altered');assert verify()['ok'] is False
  print('[PASS] actual embedded host refuses altered wheel')
 else:print('[SKIP] matching Linux SDK unavailable')
