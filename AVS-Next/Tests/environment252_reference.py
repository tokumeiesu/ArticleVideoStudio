"""Actual bundled Python helper tests; no official downloads or Flutter execution."""
import hashlib, io, json, os, pathlib, re, runpy, subprocess, sys, tarfile, tempfile, zipfile
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
F=ROOT/'Flutter/lib'
helper=runpy.run_path(str(ROOT/'Flutter/assets/environment/llama_install.py'))
# Run the actual interpreter probe verbatim in the host interpreter.
code=re.search(r'const desktopPythonProbe="([^"]+)";', (F/'environment_python.dart').read_text()).group(1)
reply=json.loads(subprocess.check_output([sys.executable,'-I','-S','-B','-c',code],text=True))
assert reply['implementation']=='cpython' and reply['bits']==64 and all(reply[k] for k in ('isolated','no_site','ignore_environment','no_user_site'))
print('[PASS] actual CPython isolated probe (host)',reply['version'])
assert len(helper['ASSETS'])==5 and all(len(v[1])==64 for v in helper['ASSETS'].values())
# Exercise the shipped extractor and receipt verifier with controlled fixtures.
with tempfile.TemporaryDirectory() as t:
 t=pathlib.Path(t);arc=t/'good.tar.gz';root=t/'content';root.mkdir()
 data=b'#!/bin/sh\necho fixture-runtime\n'
 with tarfile.open(arc,'w:gz') as a:
  e=tarfile.TarInfo('bin/llama-server');e.size=len(data);e.mode=0o755;a.addfile(e,io.BytesIO(data))
  e=tarfile.TarInfo('bin/libalias');e.type=tarfile.SYMTYPE;e.linkname='llama-server';a.addfile(e)
 helper['extract'](arc,root);assert (root/'bin/libalias').read_bytes()==data and not (root/'bin/libalias').is_symlink()
 sha=helper['digest'](arc);files={p.relative_to(root).as_posix():helper['digest'](p) for p in root.rglob('*') if p.is_file()};(root/'.avs-receipt.json').write_text(json.dumps({'archive_sha256':sha,'server':'bin/llama-server','files':files}))
 exe=helper['verify'](root,sha,'llama-server');helper['probe'](exe)
 (root/'bin/libalias').write_bytes(b'changed')
 try:helper['verify'](root,sha,'llama-server')
 except ValueError:pass
 else:raise AssertionError('changed runtime accepted')
 print('[PASS] actual tar alias, executable probe, receipt and tamper rejection (fixture binary)')
 # Full real install/commit + reuse using a fixture archive pre-populated in
 # the hash-addressed cache. Production official pins are untouched on disk.
 installed=t/'install';installed.mkdir();cached=installed/(sha+'.tar.gz');cached.write_bytes(arc.read_bytes())
 with patch.dict(helper['ASSETS'],{'linux-x64':('ubuntu-x64.tar.gz',sha)}):
  helper['install'](installed,'linux-x64');helper['install'](installed,'linux-x64')
  assert (installed/sha/'.avs-receipt.json').exists()
 print('[PASS] full fixture installation, atomic publication and verified offline reuse')

 z=t/'good.zip';out=t/'zipout';out.mkdir()
 with zipfile.ZipFile(z,'w') as f:f.writestr('bin/llama-server.exe',b'fixture')
 helper['extract'](z,out);assert (out/'bin/llama-server.exe').read_bytes()==b'fixture'
 for i,name in enumerate(['../escape','/absolute','bad\\file','NUL.txt','x/../../escape']):
  dest=t/f'bad{i}';dest.mkdir();z=t/f'bad{i}.zip'
  with zipfile.ZipFile(z,'w') as f:f.writestr(name,b'bad')
  try:helper['extract'](z,dest)
  except ValueError:pass
  else:raise AssertionError(name)
 print('[PASS] actual ZIP extraction and 5 unsafe member rejections')
 # HTTP transport simulated, fetch implementation real. Interrupted response
 # remains a .part; resumed response must match exact range and pinned digest.
 payload=b'0123456789'*100;sha=hashlib.sha256(payload).hexdigest();url='https://github.com/ggml-org/llama.cpp/releases/download/b12708/test.zip'
 class Reply(io.BytesIO):
  def __init__(self,data,status,headers):super().__init__(data);self.status=status;self.headers=headers
 class Opener:
  def __init__(self,reply,expected):self.reply=reply;self.expected=expected
  def open(self,req,timeout):assert req.get_header('Range')==self.expected;return self.reply
 fetch=helper['fetch'];mod=fetch.__globals__['urllib'].request
 dest=t/'fetch.zip';part=t/'fetch.zip.part';part.write_bytes(payload[:123])
 with patch.object(mod,'build_opener',return_value=Opener(Reply(payload[123:],206,{'Content-Range':f'bytes 123-999/1000','Content-Length':'877'}),'bytes=123-')):fetch(url,sha,dest)
 assert dest.read_bytes()==payload and not part.exists()
 bad=t/'hash.zip'
 with patch.object(mod,'build_opener',return_value=Opener(Reply(payload,200,{'Content-Length':'1000'}),None)):
  try:fetch(url,'0'*64,bad)
  except ValueError:pass
  else:raise AssertionError('bad hash accepted')
 assert not bad.exists() and not (t/'hash.zip.part').exists()
 print('[PASS] actual resume and hash verification with mocked HTTPS response')
main=(F/'main.dart').read_text();assert main.count('showEnvironmentSetup(ctx,jobs:jobs)')==1 and 'widget.onSettings!(context,productionJobs)' in main
for p in F.rglob('*.dart'):
 assert 'EnvironmentSetupButton' not in p.read_text() and 'EnvironmentFeatureButton' not in p.read_text(),p
assert 'resolveDesktopPython(context,status)' in (F/'daw_runtime.dart').read_text()
for target in ('Windows','Linux','macOS','Android','iOS'):
 s=(ROOT/'Adapters'/target/'native_library.dart').read_text();assert 'environmentPythonInstallCommand()' in s and 'environmentLlamaRid' in s
 if target in ('Android','iOS'):assert 'environmentPythonInstallCommand()=>null' in s and 'environmentLlamaRid=>null' in s
print('[PASS] settings-only catalogue, explicit job ownership and adapter gating (static)')
