"""Desktop AivisSpeech 1.2.0 installer, port of StudioSpeechProvidersR141ifix14a.
Fixed official first-volume hashes; validate and fetch EVERY contiguous split
volume, stream unpack through libarchive's bsdtar, smoke-test an owned engine.
No connection to user-supplied external HTTP endpoints or persistent server.
"""
import json, os, pathlib, re, runpy, shutil, signal, socket, subprocess, sys, tarfile, tempfile, time, urllib.request, urllib.parse, wave, io
M=runpy.run_path(str(pathlib.Path(__file__).with_name('runtime_install.py')))
H=M['H']; digest=M['digest']; report=M['report']; safe_name=H['safe_name']
TAG='1.2.0'; REPO='Aivis-Project/AivisSpeech-Engine'
RIDS={
 'win-x64':('Windows-x64','bfbceba2e14dc7f23c7f3695f9ac0381baf91b15d6544e98384574eaadd271f3'),
 'linux-x64':('Linux-x64','a4b1cc790e9a1522d880e063d788ea2c33df909e88e764d8ae5a17e3597b15b5'),
 'linux-arm64':('Linux-arm64','a1e439e564e8cd1e5b37e024d27e6e6759cbcdd993fc6d76555c8dd50431d971'),
 'osx-x64':('macOS-x64','0e0198aa4db8bd51d5d737de6fe29508c17ec75cd762f8c205f7b08af4088dfa'),
 'osx-arm64':('macOS-arm64','581a7f34afb2c5343ff8b27d6d88859083375868607657de95fad506939185df'),
}
MAX_BYTES=32*1024**3; MAX_FILES=50000

def validate_plan(rid,plan):
 platform,pin=RIDS[rid];prefix=f'AivisSpeech-Engine-{platform}-{TAG}.7z.'
 if not isinstance(plan,list) or not 1<=len(plan)<=32:raise ValueError('Invalid split archive plan')
 for i,row in enumerate(plan,1):
  if not isinstance(row,list) or len(row)!=3 or row[0]!=prefix+f'{i:03d}' or not isinstance(row[1],str) or not re.fullmatch('[0-9a-f]{64}',row[1]) or type(row[2]) is not int or not 0<row[2]<=H['LIMIT']:raise ValueError('Invalid split archive volume')
 if plan[0][1]!=pin or sum(r[2] for r in plan)>MAX_BYTES:raise ValueError('Aivis release identity/size mismatch')
 return H['hashlib'].sha256(json.dumps(plan,separators=(',',':')).encode()).hexdigest()
def parse_release(rid,raw):
 platform,pin=RIDS[rid];prefix=f'AivisSpeech-Engine-{platform}-{TAG}.7z.'
 if raw.get('tag_name')!=TAG or raw.get('draft') is not False or raw.get('prerelease') is not False:raise ValueError('Unexpected Aivis release')
 rows=[]
 for asset in raw.get('assets',[]):
  name=asset.get('name','')
  if not isinstance(name,str) or not re.fullmatch(re.escape(prefix)+r'\d{3}',name):continue
  # The old version pins volume 001. Subsequent volumes need official SHA256.
  url=f'https://github.com/{REPO}/releases/download/{TAG}/{name}'
  if asset.get('browser_download_url')!=url:raise ValueError('Unexpected official asset URL')
  sha=asset.get('digest')
  if name==prefix+'001' and sha is None:sha='sha256:'+pin
  if not isinstance(sha,str) or not re.fullmatch('sha256:[0-9a-fA-F]{64}',sha):raise ValueError('Missing official split SHA256')
  rows.append([name,sha[7:].lower(),asset.get('size')])
 rows.sort();validate_plan(rid,rows);return rows

def release_plan(rid):
 req=urllib.request.Request(f'https://api.github.com/repos/{REPO}/releases/tags/{TAG}',headers={'User-Agent':'AVS-Next','Accept':'application/vnd.github+json'})
 with urllib.request.build_opener(M['NoRedirect']()).open(req,timeout=60) as r:data=r.read(4*1024**2+1)
 if len(data)>4*1024**2:raise ValueError('Release metadata limit')
 return parse_release(rid,json.loads(data))

def mac_links771(rid):
 return rid in ('osx-arm64','osx-x64')

def checked_link771(root,path):
 # The original relative text matters for Python.framework / Mach-O lookup.
 # Resolve the complete graph before the runtime is published or executed.
 link=os.readlink(path)
 if not link or len(link)>4096 or link.startswith('/') or chr(92) in link or ':' in link or any(ord(x)<32 for x in link):
  raise ValueError('Unsafe macOS package link')
 try:target=path.resolve(strict=True)
 except (OSError,RuntimeError) as e:raise ValueError('Broken or cyclic macOS package link') from e
 if not target.is_relative_to(root.resolve(strict=True)) or not (target.is_file() or target.is_dir()):
  raise ValueError('macOS package link escapes or does not name a file/directory')
 return 'symlink-sha256:'+H['hashlib'].sha256(link.encode('utf8')).hexdigest()

def unpack_tar(stream,root,*,preserve_mac_links=False):
 # Same safe member and alias policy as the 252 installer, but streaming tar
 # from bsdtar's 7z reader and a larger bounded inventory for PyInstaller.
 seen=set(); aliases={}; mac_symlinks={};total=0
 with tarfile.open(fileobj=stream,mode='r|') as t:
  for e in t:
   raw=e.name.removeprefix('./')
   if raw in ('','.'): 
    if not e.isdir():raise ValueError('Invalid root entry')
    continue
   rel=safe_name(raw);key=rel.casefold();dest=root/rel
   if key in seen or len(seen)>=MAX_FILES:raise ValueError('Duplicate/excessive archive entries')
   seen.add(key)
   if e.isdir():dest.mkdir(parents=True,exist_ok=True);continue
   dest.parent.mkdir(parents=True,exist_ok=True)
   if e.isfile():
    total+=e.size
    if total>MAX_BYTES:raise ValueError('Aivis unpack size limit')
    with t.extractfile(e) as src,dest.open('xb') as dst:
     shutil.copyfileobj(src,dst,1024**2)
    if dest.stat().st_size!=e.size:raise ValueError('Truncated archive entry')
    if os.name!='nt':dest.chmod(0o700 if e.mode&0o111 else 0o600)
   elif e.issym() or e.islnk():
    link=e.linkname
    if not link or link.startswith('/') or '\\' in link or ':' in link:raise ValueError('Unsafe archive alias')
    source=((root if e.islnk() else dest.parent)/link).resolve()
    if not source.is_relative_to(root):raise ValueError('Archive alias escape')
    if preserve_mac_links and e.issym():
     if len(link)>4096 or any(ord(x)<32 for x in link):raise ValueError('Invalid macOS package link text')
     mac_symlinks[dest]=link
    else:aliases[dest]=source
   else:raise ValueError('Unsupported archive member')
 for dest,source in aliases.items():
  visited={dest}
  while source in aliases:
   if source in visited:raise ValueError('Cyclic archive alias')
   visited.add(source);source=aliases[source]
  if not source.is_file():raise ValueError('Non-file archive alias')
  total+=source.stat().st_size
  if total>MAX_BYTES:raise ValueError('Archive alias size limit')
  with source.open('rb') as src,dest.open('xb') as dst:shutil.copyfileobj(src,dst,1024**2)
  if os.name!='nt':dest.chmod(source.stat().st_mode&0o700)
 # No links exist while archive members are being written. Reject alias
 # parents with physical children; symlinks cannot overwrite them.
 for dest,link in mac_symlinks.items():
  if dest.exists() or dest.is_symlink():raise ValueError('macOS package link overlaps extracted content')
  os.symlink(link,dest)
 for dest in mac_symlinks:checked_link771(root,dest)
 if not seen:raise ValueError('Empty Aivis archive')

def unpack(archive,root,tool,*,preserve_mac_links=False):
 # bsdtar writes a TAR stream to stdout, never extracts into the filesystem.
 # Python above validates every member before writing, including alias paths.
 proc=subprocess.Popen([str(tool),'-cf','-','@'+str(archive)],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,stdin=subprocess.DEVNULL,cwd=root)
 try:
  unpack_tar(proc.stdout,root,preserve_mac_links=preserve_mac_links)
  while proc.stdout.read(65536):pass
  if proc.wait(timeout=30)!=0:raise ValueError('Aivis archive decode failed')
 finally:
  proc.stdout.close()
  if proc.poll() is None:proc.kill();proc.wait()

def inventory(root,*,preserve_mac_links=False):
 out={};size=0
 for p in root.rglob('*'):
  if p.is_symlink():
   if not preserve_mac_links or len(out)>=MAX_FILES:raise ValueError('Unexpected installed runtime link')
   out[p.relative_to(root).as_posix()]=checked_link771(root,p)
   continue
  if p.is_file() and p!=root/'.avs-receipt.json':
   size+=p.stat().st_size
   if len(out)>=MAX_FILES or size>MAX_BYTES:raise ValueError('Runtime inventory limit')
   out[p.relative_to(root).as_posix()]=digest(p)
 return out

def verified(root,rid):
 if root.is_symlink():raise ValueError('Invalid installed runtime root')
 rec=root/'.avs-receipt.json'
 if rec.is_symlink() or rec.stat().st_size>16*1024**2:raise ValueError('Invalid receipt')
 row=json.loads(rec.read_text(encoding='utf8'));identity=validate_plan(rid,row['volumes'])
 entry=safe_name(row['entry']);expected='run.exe' if rid=='win-x64' else 'run'
 actual=inventory(root,preserve_mac_links=mac_links771(rid))
 if row['identity']!=identity or actual!=row['files'] or entry not in actual or (root/entry).is_symlink() or pathlib.PurePosixPath(entry).name!=expected:raise ValueError('Aivis runtime integrity mismatch')
 return root/entry

def kill_owned(proc):
 if proc.poll() is None:
  if os.name=='nt':
   exe=pathlib.Path(os.environ.get('SystemRoot','C:/Windows'))/'System32/taskkill.exe'
   try:subprocess.run([str(exe),'/PID',str(proc.pid),'/T','/F'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=10)
   except (OSError,subprocess.TimeoutExpired):pass
   if proc.poll() is None:proc.kill()
  else:
   try:os.killpg(proc.pid,signal.SIGKILL)
   except ProcessLookupError:pass
  proc.wait(timeout=15)

# Shared with the production worker. The port is allocated by this process;
# never accept a caller-provided endpoint. Keep the legacy owned-process lifetime.
from contextlib import contextmanager
import threading
def managed_environment769(home,platform=None):
 # Aivis 1.2 uses platformdirs: macOS ignores XDG_DATA_HOME and expands ~/Library.
 # Only the child sees the new HOME. Never move/delete a standalone installation.
 env=dict(os.environ,XDG_DATA_HOME=str(home),LOCALAPPDATA=str(home),APPDATA=str(home))
 target_platform=sys.platform if platform is None else platform
 if target_platform=='darwin':
  env['HOME']=str(home.resolve())
 elif target_platform=='win32':
  # AivisSpeech 1.2.0 bundles platformdirs 4.9.6. Its known-folder lookup
  # beats APPDATA, so set its documented process-local overrides explicitly.
  env['WIN_PD_OVERRIDE_APPDATA']=str(home.resolve())
  env['WIN_PD_OVERRIDE_LOCAL_APPDATA']=str(home.resolve())
 return env

@contextmanager
def managed_session(exe,home,cancel=None,*,use_gpu=False,startup_timeout=600):
 runpy.run_path(str(pathlib.Path(__file__).with_name('inference_budget.py')))['guard_aivis'](exe.parent,home)
 home.mkdir(parents=True,exist_ok=True)
 with socket.socket() as listener:
  listener.bind(('127.0.0.1',0));port=listener.getsockname()[1]
 env=managed_environment769(home)
 # Managed process only. Explicit proxy/redirect rejection and loopback.
 opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),M['NoRedirect']())
 base=f'http://127.0.0.1:{port}'
 def call(path,body=None,limit=4*1024**2,timeout=30,post=False,content_type="application/json",*,content_length=None,delete=False):
  headers={'Content-Type':content_type} if body is not None else {}
  if content_length is not None:headers['Content-Length']=str(content_length)
  req=urllib.request.Request(base+path,data=body,method='DELETE' if delete else 'POST' if post else 'GET',headers=headers)
  with opener.open(req,timeout=timeout) as r:result=r.read(limit+1)
  if len(result)>limit:raise ValueError('Aivis probe response limit')
  return result
 proc=subprocess.Popen([str(exe),'--host','127.0.0.1','--port',str(port),'--disable_sentry','--use_gpu' if use_gpu else '--no-use_gpu'],cwd=exe.parent,env=env,stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,**({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
 done=threading.Event();guard=threading.Lock()
 def stop():
  with guard:kill_owned(proc)
 def watch():
  while not done.wait(.1):
   if cancel.is_set():stop();return
 if cancel is not None:threading.Thread(target=watch,daemon=True).start()
 try:
  report('AivisSpeech managed startup / initial model probe');deadline=time.monotonic()+startup_timeout
  while True:
   if cancel is not None and cancel.is_set():raise RuntimeError('Aivis cancelled')
   if proc.poll() is not None:raise RuntimeError('Aivis engine exited '+str(proc.returncode))
   if time.monotonic()>deadline:raise TimeoutError('Aivis engine startup timeout')
   try:voices=json.loads(call('/speakers',timeout=3));break
   except (OSError,ValueError):time.sleep(0.8)
  def checked_call(*args,**kwargs):
   if (cancel is not None and cancel.is_set()) or proc.poll() is not None:raise RuntimeError('Aivis session ended')
   result=call(*args,**kwargs)
   if (cancel is not None and cancel.is_set()) or proc.poll() is not None:raise RuntimeError('Aivis session ended')
   return result
  yield voices,checked_call
 finally:
  done.set();stop()

def validate_wav(wav,*,allow_silence=False):
 with wave.open(io.BytesIO(wav),'rb') as w:
  frames=w.getnframes()
  if (w.getnchannels(),w.getsampwidth(),w.getframerate())!=(1,2,24000) or frames<=0:raise ValueError('Aivis PCM probe failed')
  # Check the complete response in bounded slices. An intentional volume=0
  # is still allowed by production; the installer and normal speech refuse silence.
  has_signal=False
  while frames:
   n=min(32768,frames);pcm=w.readframes(n)
   if len(pcm)!=n*2:raise ValueError('Aivis PCM truncated')
   if not has_signal:has_signal=any(pcm)
   frames-=n
  if not has_signal and not allow_silence:raise ValueError('Aivis PCM is silent')

def smoke(exe,home):
 with managed_session(exe,home) as (voices,call):
  ids=[s['id'] for v in voices for s in v.get('styles',[]) if type(s.get('id')) is int and s.get('type','talk')=='talk']
  if not ids:raise ValueError('No installed talk voice')
  sid=ids[0];query=json.loads(call('/audio_query?'+urllib.parse.urlencode({'speaker':sid,'text':'こんにちは。'}),post=True));query.update(outputSamplingRate=24000,outputStereo=False)
  wav=call('/synthesis?'+urllib.parse.urlencode({'speaker':sid}),json.dumps(query).encode(),16*1024**2,180,True)
  validate_wav(wav)

def install(root,rid,tool):
 root.mkdir(parents=True,exist_ok=True);target=root/TAG
 if target.exists() or target.is_symlink():smoke(verified(target,rid),root/'userdata');return
 plan=release_plan(rid);identity=validate_plan(rid,plan)
 paths=[M['acquire'](root,REPO,TAG,name,sha) for name,sha,size in plan]
 if any(p.stat().st_size!=row[2] for p,row in zip(paths,plan)):raise ValueError('Split archive size mismatch')
 with tempfile.TemporaryDirectory(prefix='.stage-',dir=root) as tmp:
  t=pathlib.Path(tmp);stage=t/'content';stage.mkdir();archive=t/'joined.7z'
  with archive.open('xb') as out:
   for p in paths:
    with p.open('rb') as src:shutil.copyfileobj(src,out,1024**2)
  report('Extracting verified AivisSpeech volumes');unpack(archive,stage,tool,preserve_mac_links=mac_links771(rid))
  exe=M['unique'](stage,'run.exe' if rid=='win-x64' else 'run')
  smoke(exe,root/'userdata')
  receipt={'identity':identity,'volumes':plan,'entry':exe.relative_to(stage).as_posix(),'files':inventory(stage,preserve_mac_links=mac_links771(rid))}
  (stage/'.avs-receipt.json').write_text(json.dumps(receipt,ensure_ascii=False),encoding='utf8');stage.rename(target)
 report('AivisSpeech managed synthesis probe succeeded')
if __name__=='__main__':install(pathlib.Path(sys.argv[1]).resolve(),sys.argv[2],sys.argv[3])
