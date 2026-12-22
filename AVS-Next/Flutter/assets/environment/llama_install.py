"""Port of Foundation StudioOfficialLlmR141ifix6 (b12708) and
StudioAutoSetupR141ifix6.Fetch. Fixed official artifacts only. Installs a
runtime and probes --version; no model, inference, or external server.
"""
import hashlib, json, os, pathlib, re, shutil, stat, subprocess, sys, tarfile, tempfile, urllib.request, urllib.error, urllib.parse, zipfile
TAG='b12708'
ASSETS={
 'win-x64':('win-cpu-x64.zip','254cd841e581e43b2c0020d35af5658ec73019de8f3cc1a77c2ecd04763b2c2c'),
 'linux-x64':('ubuntu-x64.tar.gz','b5d6b0b05a264a876ec7e176caf1b040fa9eea9a57ba99670e29d5049cce13c8'),
 'linux-arm64':('ubuntu-arm64.tar.gz','ebebdde2b7956004085f3f6a94e59cff0d8392dfe14f71c8a941f7ae1a04a72e'),
 'osx-x64':('macos-x64.tar.gz','3b8b29f9d0825ed62ba48ccd3f5c3e49fd4c256dac6bf6021be092b4238c8514'),
 'osx-arm64':('macos-arm64.tar.gz','d5142244eeb296be84172276bc9b1ed1753a0f21f3ae517e5987cf8d7ed167f1'),
}
LIMIT=4*1024**3
HOSTS={'github.com','release-assets.githubusercontent.com','objects.githubusercontent.com'}
def report(text): print(text,flush=True)
def digest(path):
 with path.open('rb') as f: return hashlib.file_digest(f,'sha256').hexdigest() if hasattr(hashlib,'file_digest') else hash_stream(f)
def hash_stream(f):
 h=hashlib.sha256()
 for chunk in iter(lambda:f.read(1024**2),b''):h.update(chunk)
 return h.hexdigest()
def safe_name(name):
 parts=name.rstrip('/').split('/')
 if not parts or any(not p or p in ('.','..') or len(p)>240 or p.endswith((' ','.')) or re.search(r'[\\:<>|?*"\x00-\x1f\x7f]',p) or p.split('.')[0].upper() in {'CON','PRN','AUX','NUL',*[f'COM{i}' for i in range(1,10)],*[f'LPT{i}' for i in range(1,10)]} for p in parts):raise ValueError('Unsafe archive member: '+name)
 return '/'.join(parts)
class Redirect(urllib.request.HTTPRedirectHandler):
 def __init__(self,url): self.path=urllib.parse.urlsplit(url).path
 def redirect_request(self,req,fp,code,msg,headers,newurl):
  p=urllib.parse.urlsplit(newurl)
  if p.scheme!='https' or p.hostname not in HOSTS or p.port not in (None,443) or p.username is not None or p.password is not None or (p.hostname=='github.com' and p.path!=self.path):raise ValueError('Unexpected release redirect')
  return super().redirect_request(req,fp,code,msg,headers,newurl)
def fetch(url,sha,archive,stop=None):
 if stop is not None and stop.is_set():raise RuntimeError('Runtime acquisition cancelled')
 if archive.is_file() and not archive.is_symlink() and digest(archive)==sha:return
 if archive.exists() or archive.is_symlink():raise ValueError('Invalid cached archive; remove manually: '+str(archive))
 part=archive.with_name(archive.name+'.part')
 if part.is_symlink() or (part.exists() and not part.is_file()):raise ValueError('Invalid partial file')
 offset=part.stat().st_size if part.exists() else 0
 if offset>LIMIT:raise ValueError('Partial file limit')
 if offset and digest(part)==sha:part.rename(archive);return
 opener=urllib.request.build_opener(Redirect(url))
 req=urllib.request.Request(url,headers={'User-Agent':'AVS-Next','Accept-Encoding':'identity',**({'Range':f'bytes={offset}-'} if offset else {})})
 try: response=opener.open(req,timeout=30)
 except urllib.error.HTTPError as e:
  if e.code==416 and offset:part.unlink();raise ValueError('Resume rejected; retry from beginning') from e
  raise
 with response as r:
  if r.status==206:
   match=re.fullmatch(r'bytes (\d+)-(\d+)/(\d+)',r.headers.get('Content-Range',''))
   if not match or int(match[1])!=offset or int(match[2])+1!=int(match[3]):part.unlink(missing_ok=True);raise ValueError('Invalid Content-Range')
   total=int(match[3])
  elif r.status==200:
   offset=0;total=int(r.headers.get('Content-Length','0'))
  else:raise ValueError('Unexpected HTTP status')
  if not 0<total<=LIMIT or total<=offset or int(r.headers.get('Content-Length',str(total-offset)))!=total-offset:raise ValueError('Invalid release size')
  with part.open('ab' if offset else 'wb') as f:
   count=offset;last=-1
   while True:
    if stop is not None and stop.is_set():raise RuntimeError('Runtime acquisition cancelled')
    b=r.read(1024**2)
    if not b:break
    count+=len(b)
    if count>total:raise ValueError('Release exceeds declared size')
    f.write(b);pct=count*100//total
    if pct!=last:report(f'Download {pct}% / {count/1048576:.1f} / {total/1048576:.1f} MiB');last=pct
  if count!=total:raise IOError('Incomplete release; retry to resume')
 if stop is not None and stop.is_set():raise RuntimeError('Runtime acquisition cancelled')
 if digest(part)!=sha:part.unlink();raise ValueError('Release SHA-256 mismatch')
 part.rename(archive)
def extract(archive,root):
 seen=set();aliases={};total=0
 def member(name,size=0):
  nonlocal total
  rel=safe_name(name);key=rel.casefold()
  if key in seen or len(seen)>=2000:raise ValueError('Duplicate or excessive archive entries')
  seen.add(key);total+=size
  if total>LIMIT:raise ValueError('Extraction size limit')
  return root/rel
 def write(dest,stream,size,mode=0):
  dest.parent.mkdir(parents=True,exist_ok=True)
  with dest.open('xb') as f:
   remain=size
   while remain:
    b=stream.read(min(1024**2,remain))
    if not b:raise EOFError('Truncated archive')
    f.write(b);remain-=len(b)
  if os.name!='nt':dest.chmod(0o700 if mode&0o111 else 0o600)
 if zipfile.is_zipfile(archive):
  with zipfile.ZipFile(archive) as z:
   for e in z.infolist():
    mode=e.external_attr>>16
    if stat.S_IFMT(mode) not in (0,stat.S_IFREG,stat.S_IFDIR) or e.external_attr&0x400:raise ValueError('Unsupported ZIP entry')
    d=member(e.filename,e.file_size)
    if e.is_dir():d.mkdir(parents=True,exist_ok=True)
    else:
     with z.open(e) as f:write(d,f,e.file_size,mode)
 else:
  with tarfile.open(archive,'r|gz') as t:
   for e in t:
    d=member(e.name,e.size if e.isfile() else 0)
    if e.isdir():d.mkdir(parents=True,exist_ok=True)
    elif e.isfile():
     with t.extractfile(e) as f:write(d,f,e.size,e.mode)
    elif e.issym() or e.islnk():
     link=e.linkname
     if not link or link.startswith('/') or '\\' in link or ':' in link:raise ValueError('Unsafe tar alias')
     base=root if e.islnk() else d.parent
     source=(base/link).resolve()
     if not source.is_relative_to(root):raise ValueError('Tar alias escape')
     aliases[d]=source
    else:raise ValueError('Unsupported TAR entry')
 for dest,source in aliases.items():
  visited={dest}
  while source in aliases:
   if source in visited:raise ValueError('Cyclic alias')
   visited.add(source);source=aliases[source]
  if not source.is_file():raise ValueError('Missing alias target')
  total+=source.stat().st_size
  if total>LIMIT:raise ValueError('Alias size limit')
  dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(source,dest);dest.chmod(source.stat().st_mode&0o700)
 if not seen:raise ValueError('Empty archive')
def verify(root,sha,server_name):
 receipt=root/'.avs-receipt.json'
 if receipt.is_symlink() or receipt.stat().st_size>1024**2:raise ValueError('Invalid receipt')
 m=json.loads(receipt.read_text(encoding='utf8'))
 if m['archive_sha256']!=sha or not 1<=len(m['files'])<=2000:raise ValueError('Receipt mismatch')
 server=safe_name(m['server']);actual={p.relative_to(root).as_posix():digest(p) for p in root.rglob('*') if p.is_file() and p!=receipt and not p.is_symlink()}
 if any(p.is_symlink() for p in root.rglob('*')) or actual!=m['files'] or server not in actual or pathlib.PurePosixPath(server).name!=server_name:raise ValueError('Installed runtime integrity mismatch')
 return root/server
def probe(server):
 subprocess.run([str(server),'--version'],cwd=server.parent,check=True,timeout=30,stdin=subprocess.DEVNULL)
def install(root,rid):
 flavor,sha=ASSETS[rid];name=f'llama-{TAG}-bin-{flavor}';root=root.resolve();root.mkdir(parents=True,exist_ok=True)
 target=root/sha;server_name='llama-server.exe' if rid=='win-x64' else 'llama-server'
 if target.is_symlink():raise ValueError('Invalid runtime directory')
 if target.exists():probe(verify(target,sha,server_name));return
 archive=root/(sha+('.zip' if name.endswith('.zip') else '.tar.gz'))
 fetch(f'https://github.com/ggml-org/llama.cpp/releases/download/{TAG}/{name}',sha,archive)
 report('Extracting verified runtime')
 with tempfile.TemporaryDirectory(prefix='.stage-',dir=root) as tmp:
  stage=pathlib.Path(tmp)/'content';stage.mkdir();extract(archive,stage)
  matches=list(stage.rglob(server_name))
  if len(matches)!=1 or not matches[0].is_file():raise ValueError('Runtime entry point missing or ambiguous')
  probe(matches[0]);files={p.relative_to(stage).as_posix():digest(p) for p in stage.rglob('*') if p.is_file()}
  receipt=stage/'.avs-receipt.json'
  with receipt.open('x',encoding='utf8') as f:json.dump({'archive_sha256':sha,'server':matches[0].relative_to(stage).as_posix(),'files':files},f)
  stage.rename(target)
 report('Runtime version probe succeeded; inference not connected')

# StudioAutoAcceleratorR141ifix14f: official Windows x64 GPU artifacts.
# GPU installation is opt-in; ordinary generation never downloads executable code.
GPU_ASSETS={
 'cuda':(('llama-b12708-bin-win-cuda-12.4-x64.zip','83fd7dffdd782cb88fc5e456bede9e65a45ecee97ff2eb19cb4d056c0d57ee7d'),('cudart-llama-bin-win-cuda-12.4-x64.zip','8c79a9b226de4b3cacfd1f83d24f962d0773be79f1e7b75c6af4ded7e32ae1d6')),
 'vulkan':(('llama-b12708-bin-win-vulkan-x64.zip','71d65694e199afb2b2f7e3422c2f11726dd06c366e00bd99a0c91a462ca6486e'),),
}
# Published b12708 artifact attestation 71959162 (2026-11-25).
LINUX_GPU_ASSETS={
 'linux-x64':{
  'cuda':(('llama-b12708-bin-ubuntu-cuda-12.8-x64.tar.gz','70f5b7570e4def09e5b99ca78230ae1fdf356f836f35ef6d12eab32872271ac5'),('cudart-llama-b12708-bin-ubuntu-cuda-12.8-x64.tar.gz','f0a3ef322fd64763f945c5cb402534c85059c81673042df20b07e3adc830dbc3')),
  'vulkan':(('llama-b12708-bin-ubuntu-vulkan-x64.tar.gz','11201d1d3fc533b928379f0e6cbe27b81da24c8bd41f4346f3cede14109781ee'),),
 },
 'linux-arm64':{'vulkan':(('llama-b12708-bin-ubuntu-vulkan-arm64.tar.gz','12772f266e5a3c4438f1956979e0f4acb4993cf4f9ec232858952609d539c9be'),)},
}

def gpu_assets(root,backend):
 # Windows callers historically used arbitrary test roots; Linux roots are RID-bound.
 return (LINUX_GPU_ASSETS[root.name] if root.name in LINUX_GPU_ASSETS else GPU_ASSETS)[backend]

def gpu_server_name(root):return 'llama-server' if root.name in LINUX_GPU_ASSETS else 'llama-server.exe'

def runtime_env(exe):
 env=clean_env()
 if sys.platform=='linux' and exe.name=='llama-server' and 'accelerators' in exe.parts:
  # Official tarballs contain sibling shared libraries. Preserve the host
  # loader's standard paths, but do not inherit a conflicting injected library.
  env.pop('LD_PRELOAD',None);env.pop('LD_AUDIT',None)
  # Include only libraries inside the verified/staged release. CUDA
  # companion tarballs may have a different top-level directory.
  package=next((q for q in exe.parents if (q/'.avs-receipt.json').is_file() or q.name=='content' and q.parent.name.startswith('.stage-')),exe.parent)
  dirs={q.parent for q in package.rglob('*.so*') if q.is_file() and not q.is_symlink()}
  env['LD_LIBRARY_PATH']=os.pathsep.join(str(q) for q in [exe.parent,*sorted(dirs-{exe.parent})])
 return env
MIB=1024**2

def clean_env():
 return {k:v for k,v in os.environ.items() if not k.upper().startswith(('LLAMA_','GGML_','HF_','CUDA_VISIBLE_DEVICES','HIP_VISIBLE_DEVICES','ROCR_VISIBLE_DEVICES','VK_ICD_FILENAMES','VK_DRIVER_FILES','VK_LAYER_PATH','VK_INSTANCE_LAYERS'))}

def parse_devices(text,backend):
 prefix={'cuda':'CUDA','vulkan':'Vulkan','metal':'MTL'}[backend]
 pattern=rf'^\s*({prefix}[0-9]+):\s*([^\r\n]+?)\s*\(\s*([0-9]+)\s*MiB\s*,\s*([0-9]+)\s*MiB\s+free\s*\)\s*$'
 devices=[];seen=set()
 for m in re.finditer(pattern,text,re.M|re.I):
  ident,name,total,free=m.groups();total,free=int(total),int(free)
  if ident.casefold() in seen or not 0<=free<=total<=1024*1024 or total==0:raise ValueError('Invalid or duplicate GPU memory report')
  seen.add(ident.casefold());devices.append((ident,name[:200],free*MIB))
 return sorted(devices,key=lambda d:d[2],reverse=True)

def gpu_probe(exe,backend):
 p=subprocess.run([str(exe),'--list-devices'],cwd=exe.parent,env=runtime_env(exe),stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=30,check=True)
 if len(p.stdout)>1024**2:raise ValueError('Device inventory limit')
 devices=parse_devices(p.stdout.decode('utf8','replace'),backend)
 if not devices:raise ValueError('No verified '+backend+' device')
 return devices

def gpu_target(root,backend):return root/'accelerators'/backend/gpu_assets(root,backend)[0][1]

def gpu_verify(root,backend):
 target=gpu_target(root,backend)
 if target.is_symlink() or target.parent.is_symlink() or target.parent.parent.is_symlink():raise ValueError('GPU runtime link')
 return verify(target,gpu_assets(root,backend)[0][1],gpu_server_name(root))

def install_gpu(root,backend,stop=None):
 def check():
  if stop is not None and stop.is_set():raise RuntimeError('GPU installation cancelled')
 check();target=gpu_target(root,backend)
 if any(p.is_symlink() for p in (target,target.parent,target.parent.parent)):raise ValueError('GPU runtime link')
 target.parent.mkdir(parents=True,exist_ok=True)
 repair=False
 if target.exists():
  try:installed=gpu_verify(root,backend)
  except (OSError,ValueError,KeyError,TypeError):
   if root.name not in LINUX_GPU_ASSETS or not target.is_dir():raise
   repair=True;report('Repair corrupt GPU runtime: staging verified replacement')
  else:return gpu_probe(installed,backend)
 with tempfile.TemporaryDirectory(prefix='.stage-',dir=target.parent) as tmp:
  stage=pathlib.Path(tmp)/'content';stage.mkdir();cache=target.parent/'archives'
  if cache.is_symlink():raise ValueError('GPU archive cache link')
  cache.mkdir(exist_ok=True)
  for name,sha in gpu_assets(root,backend):
   check();archive=cache/(sha+('.zip' if name.endswith('.zip') else '.tar.gz'));fetch(f'https://github.com/ggml-org/llama.cpp/releases/download/{TAG}/{name}',sha,archive,stop);check();extract(archive,stage)
  matches=list(stage.rglob(gpu_server_name(root)))
  if len(matches)!=1 or not matches[0].is_file():raise ValueError('GPU runtime entry point missing or ambiguous')
  check();exe=matches[0];devices=gpu_probe(exe,backend);check()
  files={p.relative_to(stage).as_posix():digest(p) for p in stage.rglob('*') if p.is_file()}
  if len(files)>2000 or sum(p.stat().st_size for p in stage.rglob('*') if p.is_file())>LIMIT:raise ValueError('Combined GPU runtime limit')
  with (stage/'.avs-receipt.json').open('x',encoding='utf8') as f:json.dump(dict(archive_sha256=gpu_assets(root,backend)[0][1],server=exe.relative_to(stage).as_posix(),files=files),f)
  check()
  if repair:
   # Keep corrupt bytes until a new, verified and device-probed candidate exists.
   recovery=pathlib.Path(tempfile.mkdtemp(prefix='.gpu-recovery-',dir=target.parent));old=recovery/'runtime'
   target.rename(old)
   try:stage.rename(target)
   except BaseException:
    old.rename(target);recovery.rmdir();raise
  else:stage.rename(target)
 return devices

def windows_candidates():
 # Equivalent to legacy SystemDll(... System32); no driver installation.
 if os.name!='nt':return []
 import ctypes
 out=[]
 for backend,dll in [('cuda','nvcuda.dll'),('vulkan','vulkan-1.dll')]:
  try:ctypes.WinDLL(dll,winmode=0x800);out.append(backend)
  except OSError:pass
 return out

def windows_npu():
 if os.name!='nt':return 'NPU inventory unavailable'
 import ctypes
 buf=ctypes.create_unicode_buffer(32768);n=ctypes.windll.kernel32.GetSystemDirectoryW(buf,len(buf))
 if not 0<n<len(buf):return 'NPU inventory unavailable'
 exe=pathlib.Path(buf.value)/'WindowsPowerShell/v1.0/powershell.exe'
 query=r"[Console]::OutputEncoding = [System.Text.Encoding]::UTF8; Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -eq 0 -and ($_.PNPClass -eq 'ComputeAccelerator' -or $_.Name -match '\b(NPU|Neural Processing|AI Boost|Ryzen AI|Hexagon)\b') } | Select-Object -ExpandProperty Name"
 try:
  p=subprocess.run([str(exe),'-NoProfile','-NonInteractive','-Command',query],cwd=exe.parent,stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,timeout=12,check=True)
  lines=p.stdout.decode('utf8','replace').splitlines()[:5]
  return 'NPU candidate: '+(' / '.join(' '.join(x.split())[:150] for x in lines) if lines else 'not detected')+' (execution not connected)'
 except (OSError,subprocess.SubprocessError):return 'NPU inventory unavailable (execution not connected)'

def gpu_need(model_bytes,context):
 # StudioAutoAcceleratorR141ifix14f.DraftBytes / LegacyPeak; estimate, not measurement.
 if not 0<model_bytes or not 2048<=context<=16384:raise ValueError('GPU budget input')
 return 2*model_bytes+1024*MIB+max(0,context-4096)*256*1024

def windows_host_available():
 if os.name!='nt':return None
 import ctypes
 class Status(ctypes.Structure):
  _fields_=[('length',ctypes.c_uint32),('load',ctypes.c_uint32)]+[(k,ctypes.c_uint64) for k in ('total','available','page_total','page_available','virtual_total','virtual_available','extended')]
 m=Status();m.length=ctypes.sizeof(m)
 if not ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m)):return None
 return m.available

def choose_gpu(root,model_bytes,context,backends=('cuda','vulkan')):
 need=gpu_need(model_bytes,context)
 available=windows_host_available()
 if available is None or available<need+max(256*MIB,(available+9)//10)+512*MIB:
  report('Backend GPU host RAM budget unavailable/insufficient');return None
 for backend in backends:
  if not gpu_target(root,backend).exists():continue
  try:
   exe=gpu_verify(root,backend)
   for ident,name,free in gpu_probe(exe,backend):
    # Include legacy 512 MiB margin plus conservative editing reserve.
    if free>=need+512*MIB+max(256*MIB,(free+9)//10)+256*MIB:
     return exe,backend,ident,name,free
   report('Backend '+backend+' insufficient free VRAM; checking next route')
  except (OSError,ValueError,KeyError,TypeError,subprocess.SubprocessError) as e:report('Backend '+backend+' unavailable: '+str(e)[:240])
 return None

def reserved_cuda(root,model_bytes,context):
 # The app already reserved the single physical NVIDIA pool. Fresh device
 # enumeration checks that the intended device still exists and fits, without
 # selecting a different GPU or silently falling back after admission.
 if any(k.upper() in ('CUDA_VISIBLE_DEVICES','GGML_CUDA_VISIBLE_DEVICES','CUDA_DEVICE_ORDER') for k in os.environ):raise ValueError('CUDA visibility override is unsupported')
 exe=gpu_verify(root,'cuda');devices=gpu_probe(exe,'cuda')
 if len(devices)!=1 or devices[0][0].casefold()!='cuda0':raise ValueError('Reserved single CUDA0 device unavailable')
 ident,name,free=devices[0];need=gpu_need(model_bytes,context)+512*MIB
 if free-max(256*MIB,(free+9)//10)-256*MIB<need:report('Backend CUDA estimated VRAM insufficient; attempting runtime load')
 return exe,'cuda',ident,name,free

if __name__=='__main__':
 install(pathlib.Path(sys.argv[1]),sys.argv[2])
