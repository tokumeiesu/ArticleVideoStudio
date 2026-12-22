"""Actual 255 installer with fixture archive/HTTP engine; no official binaries.
The bsdtar 7z conversion itself is not available in this test host.
"""
import io,json,os,pathlib,runpy,sys,tarfile,tempfile,subprocess,shutil
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]; assets=ROOT/'Flutter/assets/environment';m=runpy.run_path(str(assets/'aivis_install.py'));g=m['install'].__globals__
rid='linux-x64';platform,pin=m['RIDS'][rid];prefix=f'AivisSpeech-Engine-{platform}-1.2.0.7z.'
def asset(i,sha=pin,size=32):
 name=prefix+f'{i:03}';return dict(name=name,digest='sha256:'+sha,size=size,browser_download_url=f'https://github.com/{m["REPO"]}/releases/download/1.2.0/{name}')
def release(*rows):return dict(tag_name='1.2.0',draft=False,prerelease=False,assets=rows)
assert len(m['parse_release'](rid,release(asset(2,'a'*64),asset(1))))==2
for raw in (release(asset(1,'b'*64)),release(asset(1),asset(3)),release(asset(1),asset(1)),release(asset(1),dict(asset(2),digest=None)),release(dict(asset(1),browser_download_url='https://example.org/a'))):
 try:m['parse_release'](rid,raw)
 except ValueError:pass
 else:raise AssertionError('invalid split plan accepted')
print('[PASS] fixed legacy first hash, contiguous split plan and official volume metadata, five rejection cases')

def tar_bytes(rows):
 b=io.BytesIO()
 with tarfile.open(fileobj=b,mode='w') as t:
  for name,value in rows:
   info=tarfile.TarInfo(name)
   if isinstance(value,tuple):info.type=tarfile.SYMTYPE;info.linkname=value[0];t.addfile(info)
   else:info.size=len(value);info.mode=0o755;t.addfile(info,io.BytesIO(value))
 b.seek(0);return b
fixture=f'''#!{sys.executable}
import argparse,json,io,wave
from http.server import BaseHTTPRequestHandler,HTTPServer
p=argparse.ArgumentParser();p.add_argument('--host');p.add_argument('--port',type=int);p.add_argument('--no-use_gpu',action='store_true');a=p.parse_args()
class Handler(BaseHTTPRequestHandler):
 def send(self,data):
  self.send_response(200);self.send_header('Content-Length',str(len(data)));self.end_headers();self.wfile.write(data)
 def do_GET(self):self.send(json.dumps([{{'name':'fixture','styles':[{{'id':7,'type':'talk'}}]}}]).encode())
 def do_POST(self):
  if self.path.startswith('/audio_query?'):self.send(b'{{}}');return
  query=json.loads(self.rfile.read(int(self.headers['Content-Length'])));assert query['outputSamplingRate']==24000 and query['outputStereo']==False
  b=io.BytesIO()
  with wave.open(b,'wb') as w:w.setparams((1,2,24000,0,'NONE','not compressed'));w.writeframes(b'\\x01\\x00'*240)
  self.send(b.getvalue())
HTTPServer((a.host,a.port),Handler).serve_forever()
'''.encode()
with tempfile.TemporaryDirectory() as td:
 t=pathlib.Path(td);root=t/'installed';root.mkdir();archive=tar_bytes([('engine/run',fixture),('engine/data',b'fixture'),('engine/alias',('data',))]).read();split=len(archive)//2;volumes=[archive[:split],archive[split:]];paths=[]
 for i,b in enumerate(volumes,1):p=t/(prefix+f'{i:03}');p.write_bytes(b);paths.append(p)
 # pin substitute only for the fixture. Production plan above uses original hashes.
 plan=[[p.name,m['digest'](p),p.stat().st_size] for p in paths]
 def unpack_fixture(arc,stage,tool):
  assert arc.read_bytes()==archive
  with arc.open('rb') as f:m['unpack_tar'](f,stage)
 with patch.dict(m['RIDS'],{rid:(platform,plan[0][1])}),patch.dict(g,{'release_plan':lambda rid:plan,'unpack':unpack_fixture}),patch.dict(m['M'],{'acquire':lambda root,repo,tag,name,sha:next(p for p in paths if p.name==name)}):
  m['install'](root,rid,'fixture');target=root/m['TAG'];assert (target/'engine/alias').read_bytes()==b'fixture'
  with patch.dict(g,{'release_plan':lambda rid:(_ for _ in ()).throw(AssertionError('network requested on reuse'))}):m['install'](root,rid,'')
  (target/'engine/data').write_bytes(b'changed')
  try:m['install'](root,rid,'')
  except ValueError:pass
  else:raise AssertionError('tamper accepted')
 for i,rows in enumerate([[('../escape',b'x')],[('safe',('../../escape',))],[('A',b'x'),('a',b'x')],[('x',('y',)),('y',('x',))]]):
  dest=t/str(i);dest.mkdir()
  try:m['unpack_tar'](tar_bytes(rows),dest)
  except ValueError:pass
  else:raise AssertionError('unsafe tar accepted')
 print('[PASS] actual streaming TAR extraction, split assembly, owned HTTP fixture PCM probe, offline archive reuse, tamper and path/alias rejection')
# Verify real approved absolute Git/CMake paths and their --version commands.
for name in ('git','cmake','cc','c++'):
 path=shutil.which(name);assert path,name
 with patch.dict(os.environ,{'AVS_SETUP_'+name.upper():path}):
  assert m['M']['build_tool'](name)==path
  subprocess.run([path,'--version'],stdout=subprocess.DEVNULL,check=True,timeout=15)
with patch.dict(os.environ,{'AVS_SETUP_GIT':'relative/git'}):
 try:m['M']['build_tool']('git')
 except ValueError:pass
 else:raise AssertionError('relative executable accepted')
print('[PASS] actual Git/CMake/C/C++ tool invocation and invalid explicit path rejection; .NET SDK not installed/tested')
ui=(ROOT/'Flutter/lib/environment_setup.dart').read_text();assert 'setupAivisRuntime(context)' in ui and 'setupBuildTools(context)' in ui
assert 'resolveBuildTools(context' in (ROOT/'Flutter/lib/environment_openutau.dart').read_text() and 'resolveBuildTools(context' in (ROOT/'Flutter/lib/environment_speech.dart').read_text()
print('[PASS] settings-only Aivis/toolchain catalogue and dependency chaining (static)')
