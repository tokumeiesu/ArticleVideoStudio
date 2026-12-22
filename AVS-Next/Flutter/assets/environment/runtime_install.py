"""Foundation StudioOfficialSpeechR141ifix7 and StudioAudioSetupR141ifix8.
Reuse the 252 fixed-download, safe extraction and receipt verifier. No external
servers, arbitrary URLs, project commands or model inference endpoint.
"""
import json, os, pathlib, re, runpy, shutil, subprocess, sys, tempfile, urllib.request, wave
H=runpy.run_path(str(pathlib.Path(__file__).with_name('llama_install.py')))
fetch,extract,digest,verify,report=(H[k] for k in ('fetch','extract','digest','verify','report'))
VOICE_TAG='0.16.4'
VOICE_RIDS={
 'win-x64':('win_amd64','win-x64'),
 'linux-x64':('manylinux_2_34_x86_64','linux-x64'),
 'linux-arm64':('manylinux_2_34_aarch64','linux-arm64'),
 'osx-x64':('macosx_10_12_x86_64','osx-x86_64'),
 'osx-arm64':('macosx_11_0_arm64','osx-arm64'),
}
WHISPER_TAG='v1.8.3'
WHISPER_COMMIT='2eeeba56e9edd762b4b38467bab96c2517163158'
WHISPER_SHA='d824b1e37599f882b396e73f1ee0bfd5d0529f700314c48311dcbd00b803321d'
VVM_SHA='917e592cae92a02fb7668bd9e168df4e39c8ab2f5302c2be71906c70ec4e2df2'
# Exact dictionary pin reused from Foundation AndroidSpeech-E10d build script.
DICT_SHA='fe6ba0e43542cef98339abdffd903e062008ea170b04e7e2a35da805902f382a'
WIN_WHEEL='16f0f59e6175220162b709b5a24de9c3766e14b54ab71338c2b9484f1a8f1794'
WIN_ONNX='1bf9635d1c0ffd4e7345e0f628cecbabde65782c73c5051d52a52e7edf7ce11c'
class NoRedirect(urllib.request.HTTPRedirectHandler):
 def redirect_request(self,*args,**kwargs):raise ValueError('Unexpected API redirect')
def asset_digest(repo,tag,name,raw):
 # Port of ParseAsset: require exact fixed asset, official URL and SHA-256.
 if raw.get('tag_name')!=tag or raw.get('draft') is not False or (raw.get('prerelease') is not False and (repo,tag)!=('VOICEVOX/onnxruntime-builder','voicevox_onnxruntime-1.23.2')):raise ValueError('Release identity mismatch')
 url=f'https://github.com/{repo}/releases/download/{tag}/{name}'
 rows=[a for a in raw.get('assets',[]) if a.get('name')==name]
 if len(rows)!=1:raise ValueError('Missing or ambiguous official asset')
 a=rows[0];h=a.get('digest');size=a.get('size')
 if a.get('browser_download_url')!=url or not isinstance(h,str) or not re.fullmatch('sha256:[0-9a-fA-F]{64}',h) or type(size) is not int or not 0<size<=2*1024**3:raise ValueError('Official asset digest missing or invalid')
 return h[7:].lower()
def official_digest(repo,tag,name):
 req=urllib.request.Request(f'https://api.github.com/repos/{repo}/releases/tags/{tag}',headers={'User-Agent':'AVS-Next','Accept':'application/vnd.github+json'})
 with urllib.request.build_opener(NoRedirect()).open(req,timeout=60) as r:raw=r.read(4*1024**2+1)
 if len(raw)>4*1024**2:raise ValueError('Release metadata limit')
 return asset_digest(repo,tag,name,json.loads(raw))
def acquire(root,repo,tag,name,sha):
 cache=root/'downloads';cache.mkdir(exist_ok=True)
 p=cache/(sha+'-'+name)
 report('Preparing '+name);fetch(f'https://github.com/{repo}/releases/download/{tag}/{name}',sha,p)
 return p

def inventory(root):
 if any(p.is_symlink() for p in root.rglob('*')):raise ValueError('Unexpected runtime link')
 return {p.relative_to(root).as_posix():digest(p) for p in root.rglob('*') if p.is_file() and p!=root/'.avs-receipt.json'}
def publish(stage,target,identity,entry):
 files=inventory(stage)
 with (stage/'.avs-receipt.json').open('x',encoding='utf8') as f:json.dump({'archive_sha256':identity,'server':entry.relative_to(stage).as_posix(),'files':files},f)
 stage.rename(target)
def probe_cli(exe):
 subprocess.run([str(exe),'--help'],cwd=exe.parent,stdin=subprocess.DEVNULL,check=True,timeout=30)
# Windows CUDA 12 puts x64 runtime libraries in bin; newer 13 toolkits
# also use bin/x64. Use the PE imports produced by this build, not a fixed DLL
# major, arbitrary PATH copies, or DLLs for the toolkit's other target arch.
_CUDA_DLL798=re.compile(r'^(?:cudart64|cublas64|cublaslt64|nvjitlink|nvrtc64|nvrtc-builtins64)_[0-9_]+\.dll$',re.I)

def _pe_cuda_imports798(path):
 import struct
 with path.open('rb') as f:
  length=f.seek(0,2)
  def read(at,size):
   if min(at,size)<0 or at+size>length:raise ValueError('Truncated CUDA PE: '+path.name)
   f.seek(at);return f.read(size)
  def u16(at):return struct.unpack('<H',read(at,2))[0]
  def u32(at):return struct.unpack('<I',read(at,4))[0]
  if read(0,2)!=b'MZ':raise ValueError('Invalid CUDA PE: '+path.name)
  pe=u32(0x3c)
  if read(pe,4)!=b'PE\0\0' or u16(pe+4)!=0x8664:raise ValueError('CUDA binary is not Windows x64: '+path.name)
  sections,optional=u16(pe+6),u16(pe+20)
  opt=pe+24
  if not 1<=sections<=96 or optional<112 or u16(opt)!=0x20b:raise ValueError('Invalid CUDA PE64 metadata')
  count=min(u32(opt+108),(optional-112)//8)
  table=[]
  for i in range(sections):
   at=opt+optional+40*i
   va,raw,off=u32(at+12),u32(at+16),u32(at+20)
   if raw:table.append((va,va+raw,off))
  def rva(value):
   for a,b,off in table:
    if a<=value<b:return off+(value-a)
   raise ValueError('Invalid CUDA PE import RVA')
  names=set()
  for index,stride,name_at in ((1,20,12),(13,32,4)):
   if index>=count:continue
   directory=opt+112+index*8
   address,size=u32(directory),u32(directory+4)
   if not address or not size:continue
   for i in range(min(size//stride,4096)):
    desc=read(rva(address+i*stride),stride)
    if not any(desc):break
    if index==13 and struct.unpack_from('<I',desc)[0]!=1:raise ValueError('Unsupported delay import descriptor')
    name=rva(struct.unpack_from('<I',desc,name_at)[0])
    raw=read(name,min(256,length-name)).split(b'\0',1)[0]
    parsed=raw.decode('ascii')
    if _CUDA_DLL798.fullmatch(parsed):names.add(parsed.lower())
  return names

def stage_windows_cuda798(executable,sdk):
 sdk=pathlib.Path(sdk).resolve(strict=True)
 stage=executable.parent
 pending=_pe_cuda_imports798(executable)
 if not any(name.startswith('cublas64_') for name in pending):raise ValueError('CUDA cuBLAS import is missing')
 copied=set()
 while pending:
  name=min(pending);pending.remove(name)
  if name in copied:continue
  choices=[sdk/'bin'/'x64'/name,sdk/'bin'/name]
  selected=next((p for p in choices if p.is_file()),None)
  if selected is None or selected.is_symlink() or not selected.resolve(strict=True).is_relative_to(sdk):
   raise ValueError('Selected CUDA Toolkit is missing the linked x64 DLL: '+name)
  nested=_pe_cuda_imports798(selected)
  if (stage/name).exists():raise ValueError('Duplicate CUDA DLL: '+name)
  shutil.copy2(selected,stage/name)
  copied.add(name);pending.update(nested-copied)
  if len(copied)>32:raise ValueError('CUDA dependency inventory limit')
 return sorted(copied)



def unique(root,name):
 rows=[p for p in root.rglob(name) if p.is_file()]
 if len(rows)!=1:raise ValueError('Missing or ambiguous '+name)
 return rows[0]
def build_tool(name):
 approved=os.environ.get('AVS_SETUP_'+name.upper())
 if approved:
  p=pathlib.Path(approved)
  if not p.is_absolute() or not p.is_file() or not os.access(p,os.X_OK):raise ValueError('Invalid approved build tool: '+name)
  return str(p)
 for base in ('/usr/bin','/usr/local/bin','/opt/homebrew/bin','/opt/local/bin'):
  p=pathlib.Path(base)/name
  if p.is_file() and os.access(p,os.X_OK):return str(p)
 raise FileNotFoundError('Required build tool: '+name)
def linux_cuda_toolkit543(nvcc, version_probe):
 # The selected SDK root must come from the resolved nvcc, not the global cuda symlink.
 p=pathlib.Path(nvcc)
 if not p.is_absolute() or p.name!='nvcc' or not p.is_file() or not os.access(p,os.X_OK):raise ValueError('Invalid Linux CUDA compiler')
 p=p.resolve();sdk=p.parent.parent
 if p.name!='nvcc' or p.parent.name!='bin' or not all((sdk/'include'/h).is_file() for h in ('cuda.h','cuda_runtime.h','cublas_v2.h')):raise ValueError('Incomplete Linux CUDA Toolkit')
 if not re.search(r'release 12\.(8|9),',version_probe(p)):raise ValueError('CUDA 12.8/12.9 required')
 return sdk,p

def gpu_index544(index):
 if type(index) is not int or not -1<=index<=63:raise ValueError('GPU index must be -1 (auto) or 0..63')
 return index

def gpu_env544(index, env=None):
 index=gpu_index544(index);result=dict(os.environ if env is None else env)
 result.pop('AVS_GPU_ORDINAL544',None)
 if index>=0:result['AVS_GPU_ORDINAL544']=str(index)
 return result

# Physical CUDA identity is independent of CUDA/NVML ordinal order. This path
# intentionally refuses externally masked devices and non-physical/MIG UUIDs.
def cuda_ids552():
 import ctypes as C, uuid
 if (os.name!='nt' and sys.platform!='linux') or any(k in os.environ for k in ('CUDA_VISIBLE_DEVICES','GGML_CUDA_VISIBLE_DEVICES','CUDA_DEVICE_ORDER')):
  raise ValueError('Physical CUDA selection requires an unmasked desktop driver')
 if os.name=='nt':
  system=pathlib.Path(os.environ['SystemRoot'])/'System32'
  if not system.is_absolute():raise ValueError('System32 path required')
  driver=C.CDLL(str(system/'nvcuda.dll'));nvml=C.CDLL(str(system/'nvml.dll'))
 else:driver=C.CDLL('libcuda.so.1');nvml=C.CDLL('libnvidia-ml.so.1')
 I=C.c_int;U=C.c_uint;P=C.c_void_p
 class UUID(C.Structure):_fields_=[('bytes',C.c_ubyte*16)]
 def call(lib,name,types,*args):
  f=getattr(lib,name);f.argtypes=types;f.restype=I
  if f(*args)!=0:raise RuntimeError(name+' failed')
 call(driver,'cuInit',[U],0);count=I();call(driver,'cuDeviceGetCount',[C.POINTER(I)],C.byref(count))
 if not 1<=count.value<=128:raise ValueError('Invalid CUDA device count')
 call(nvml,'nvmlInit_v2',[])
 try:
  ids=[]
  for i in range(count.value):
   dev=I();uid=UUID();handle=P();out=C.create_string_buffer(96)
   call(driver,'cuDeviceGet',[C.POINTER(I),I],C.byref(dev),i)
   call(driver,'cuDeviceGetUuid_v2',[C.POINTER(UUID),I],C.byref(uid),dev)
   identity='GPU-'+str(uuid.UUID(bytes=bytes(uid.bytes)))
   if not valid_cuda_uuid552(identity) or identity in ids:raise ValueError('Invalid or ambiguous CUDA UUID')
   call(nvml,'nvmlDeviceGetHandleByUUID',[C.c_char_p,C.POINTER(P)],identity.encode('ascii'),C.byref(handle))
   call(nvml,'nvmlDeviceGetUUID',[P,C.POINTER(C.c_char),U],handle,out,len(out))
   if out.value.decode('ascii')!=identity:raise ValueError('CUDA physical UUID mismatch')
   ids.append(identity)
  return ids
 finally:call(nvml,'nvmlShutdown',[])

def valid_cuda_uuid552(value):
 return isinstance(value,str) and re.fullmatch(r'GPU-[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}',value) is not None and value!='GPU-00000000-0000-0000-0000-000000000000'

def require_cuda_uuid552(value):
 if not valid_cuda_uuid552(value) or cuda_ids552().count(value)!=1:raise ValueError('Selected physical CUDA GPU unavailable; reselect in Settings')
 return value

def gpu_cli_selector552(value):
 return int(value) if re.fullmatch(r'-?[0-9]+',value) else value

def gpu_selection552(backend,selector,*,setup=False):
 if type(selector) is int:return gpu_index544(selector),None
 if backend!='cuda' or not isinstance(selector,str):raise ValueError('Physical selection requires CUDA')
 if selector.startswith('physical:'):
  if not setup or not re.fullmatch(r'physical:(0|[1-9][0-9]*)',selector):raise ValueError('Physical GPU selection requires setup')
  index=gpu_index544(int(selector.split(':')[1]));ids=cuda_ids552()
  if index>=len(ids):raise ValueError('Selected CUDA GPU unavailable')
  return -1,require_cuda_uuid552(ids[index])
 return -1,require_cuda_uuid552(selector)

def gpu_env552(index,identity=None):
 if identity is None:return gpu_env544(index)
 if index!=-1:raise ValueError('Conflicting CUDA selectors')
 # CUDA renumbers the single UUID-visible device to zero in the fresh worker.
 identity=require_cuda_uuid552(identity);env=gpu_env544(0)
 env['CUDA_VISIBLE_DEVICES']=identity
 return env

def valid_metal_identity553(value):
 return isinstance(value,str) and re.fullmatch(r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}:[0-9a-f]{16}',value) is not None and not value.startswith('00000000-0000-0000-0000-000000000000:') and not value.endswith(':0000000000000000')

def gpu_selection553(backend,selector,*,setup=False):
 if isinstance(selector,str) and selector.startswith('metal:'):
  if backend!='metal':raise ValueError('Metal identity requires Metal backend')
  value=selector[6:]
  if value=='select' and setup:return -1,None,value,None
  if not valid_metal_identity553(value):raise ValueError('Invalid Metal boot identity')
  return -1,None,value,None
 if isinstance(selector,str) and selector.startswith('vulkan:'):
  if backend!='vulkan':raise ValueError('Vulkan identity requires Vulkan backend')
  value=selector[7:]
  if setup and re.fullmatch(r'select:(?:0|[1-9][0-9]?)',value) and int(value[7:])<=63:return -1,None,None,value
  if not valid_vulkan_identity553(value):raise ValueError('Invalid Vulkan physical identity')
  return -1,None,None,value
 index,cuda=gpu_selection552(backend,selector,setup=setup)
 return index,cuda,None,None

def valid_vulkan_identity553(value):
 return isinstance(value,str) and re.fullmatch(r"[0-9a-f]{32}",value) is not None and value!="0"*32

def saved_llama_gpu554(root,backend):
 # Opt-in only: do not silently turn a saved physical preference into auto.
 p=root/'normal-cuda552.txt'
 if p.is_symlink() or not p.is_file() or p.stat().st_size>64:raise ValueError('Select and verify a physical LLM GPU in AVS Settings')
 value=p.read_text(encoding='ascii')
 if value=='auto':raise ValueError('No saved physical LLM GPU; select one in AVS Settings')
 gpu_selection553(backend,value)
 return value

def saved_whisper_gpu554(record):
 cuda=record.get('cuda_uuid552');metal=record.get('metal_boot553')
 if cuda is not None and metal is not None:raise ValueError('Conflicting saved Whisper GPUs')
 if cuda is not None:
  if not valid_cuda_uuid552(cuda):raise ValueError('Invalid saved Whisper CUDA UUID')
  value=cuda
 elif metal is not None:
  if not valid_metal_identity553(metal):raise ValueError('Invalid saved Whisper Metal identity')
  value='metal:'+metal
 else:raise ValueError('No saved physical Whisper GPU; select one in AVS Settings')
 gpu_selection553(record.get('backend'),value)
 return value

def gpu_env553(index,cuda=None,metal=None,vulkan=None):
 env=gpu_env552(index,cuda);env.pop('AVS_METAL_IDENTITY553',None);env.pop('AVS_VULKAN_IDENTITY553',None)
 if metal is not None:
  if index!=-1 or cuda is not None or not (metal=='select' or valid_metal_identity553(metal)):raise ValueError('Conflicting Metal selectors')
  env['AVS_GPU_ORDINAL544']='0';env['AVS_METAL_IDENTITY553']=metal
 if vulkan is not None:
  if index!=-1 or cuda is not None or metal is not None or not (valid_vulkan_identity553(vulkan) or (re.fullmatch(r'select:(?:0|[1-9][0-9]?)',vulkan) and int(vulkan[7:])<=63)):raise ValueError('Conflicting Vulkan selectors')
  env['AVS_VULKAN_IDENTITY553']=vulkan
 return env

def metal_receipt553(job,expected):
 path=job/'metal-identity553.txt'
 if path.is_symlink() or not path.is_file() or path.stat().st_size!=53:raise ValueError('Missing Metal identity receipt')
 value=path.read_text(encoding='ascii')
 if not valid_metal_identity553(value) or (expected!='select' and value!=expected):raise ValueError('Metal device or OS boot changed; reselect GPU')
 return value

def vulkan_receipt553(job,expected):
 path=job/'vulkan-identity553.txt'
 if path.is_symlink() or not path.is_file() or path.stat().st_size!=32:raise ValueError('Missing Vulkan identity receipt')
 value=path.read_text(encoding='ascii')
 if not valid_vulkan_identity553(value) or (not expected.startswith('select:') and value!=expected):raise ValueError('Vulkan device changed; reselect GPU')
 return value

def whisper(root,rid):
 target=root/WHISPER_TAG
 if target.is_symlink():raise ValueError('Invalid runtime directory')
 if rid=='win-x64':
  if target.exists():probe_cli(verify(target,WHISPER_SHA,'whisper-cli.exe'));return
  arc=acquire(root,'ggml-org/whisper.cpp',WHISPER_TAG,'whisper-bin-x64.zip',WHISPER_SHA)
  with tempfile.TemporaryDirectory(prefix='.stage-',dir=root) as tmp:
   stage=pathlib.Path(tmp)/'content';stage.mkdir();extract(arc,stage);exe=unique(stage,'whisper-cli.exe');probe_cli(exe);publish(stage,target,WHISPER_SHA,exe)
 else:
  # Same fixed release and commit-prefix guard as InstallUnix443. No source
  # archive SHA pin exists in the legacy source; verify full remote tag HEAD.
  marker=target/'source-commit.txt'
  if target.exists():
   commit=marker.read_text().strip()
   if commit!=WHISPER_COMMIT:raise ValueError('Whisper source commit mismatch')
   probe_cli(verify(target,commit,'whisper-cli'));return
  git,cmake=build_tool('git'),build_tool('cmake')
  remote='https://github.com/ggml-org/whisper.cpp.git'
  env={k:v for k,v in os.environ.items() if not k.startswith('GIT_')};env.update(GIT_CONFIG_NOSYSTEM='1',GIT_CONFIG_GLOBAL=os.devnull,GIT_TERMINAL_PROMPT='0')
  args=[git,'-c','core.hooksPath=/dev/null','-c','protocol.file.allow=never','-c','http.followRedirects=false']
  refs=subprocess.check_output([*args,'ls-remote',remote,'refs/tags/'+WHISPER_TAG,'refs/tags/'+WHISPER_TAG+'^{}'],env=env,text=True,timeout=60).splitlines()
  pairs=dict((b,a) for a,b in (s.split('\t') for s in refs));commit=pairs.get('refs/tags/'+WHISPER_TAG+'^{}',pairs.get('refs/tags/'+WHISPER_TAG,''))
  if commit!=WHISPER_COMMIT:raise ValueError('Whisper source release identity')
  with tempfile.TemporaryDirectory(prefix='.stage-',dir=root) as tmp:
   temp=pathlib.Path(tmp);src=temp/'src';build=temp/'build';stage=temp/'content';stage.mkdir()
   report('Cloning fixed whisper.cpp source')
   subprocess.run([*args,'clone','--depth','1','--branch',WHISPER_TAG,'--single-branch','--no-recurse-submodules',remote,str(src)],env=env,check=True,timeout=600)
   actual=subprocess.check_output([*args,'-C',str(src),'rev-parse','HEAD'],env=env,text=True,timeout=30).strip()
   if actual!=commit:raise ValueError('Whisper source HEAD mismatch')
   report('Building whisper.cpp CPU runtime')
   subprocess.run([cmake,'-S',str(src),'-B',str(build),'-DCMAKE_BUILD_TYPE=Release','-DBUILD_SHARED_LIBS=OFF','-DGGML_NATIVE=OFF','-DGGML_METAL=OFF','-DGGML_OPENMP=OFF','-DGGML_BLAS=OFF','-DWHISPER_BUILD_EXAMPLES=ON','-DWHISPER_BUILD_TESTS=OFF','-DWHISPER_BUILD_SERVER=OFF'],check=True,timeout=180)
   subprocess.run([cmake,'--build',str(build),'--config','Release','--target','whisper-cli','--parallel',str(min(4,os.cpu_count() or 1))],check=True,timeout=1800)
   exe=stage/'whisper-cli';shutil.copy2(unique(build,'whisper-cli'),exe);exe.chmod(0o700);(stage/'source-commit.txt').write_text(commit+'\n');probe_cli(exe);publish(stage,target,commit,exe)
 report('whisper.cpp runtime probe succeeded; model setup is separate')

def voice_plan(rid):
 wheel,ort=VOICE_RIDS[rid];wheel=f'voicevox_core-{VOICE_TAG}-cp310-abi3-{wheel}.whl';ort=f'voicevox_onnxruntime-{ort}-1.23.2.tgz'
 a=('VOICEVOX/voicevox_core',VOICE_TAG,wheel);b=('VOICEVOX/onnxruntime-builder','voicevox_onnxruntime-1.23.2',ort)
 return [(*a,WIN_WHEEL if rid=='win-x64' else official_digest(*a)),(*b,WIN_ONNX if rid=='win-x64' else official_digest(*b)),('VOICEVOX/voicevox_vvm',VOICE_TAG,'0.vvm',VVM_SHA),('r9y9/open_jtalk','v1.11.1','open_jtalk_dic_utf_8-1.11.tar.gz',DICT_SHA)]
def smoke_voice(stage,worker):
 # Reuse the actual legacy synthesis worker and both known normal styles.
 runpy.run_path(str(pathlib.Path(__file__).with_name('inference_budget.py')))['guard_voicevox'](stage)
 with tempfile.TemporaryDirectory(prefix='avs-voice-probe-') as tmp:
  job=pathlib.Path(tmp);home=job/'home';home.mkdir()
  (job/'request.json').write_text(json.dumps({'schema':1,'lines':[{'styleId':3,'text':'こんにちは。'},{'styleId':2,'text':'音声の確認です。'}],'speed':1,'pitch':0,'intonation':1,'volume':1,'gapMs':0},ensure_ascii=False),encoding='utf8')
  env={k:v for k,v in os.environ.items() if k.upper() in ('SYSTEMROOT','WINDIR','LANG','LC_ALL')};env.update({k:str(home) for k in ('HOME','USERPROFILE','LOCALAPPDATA','APPDATA','TEMP','TMP','TMPDIR')});env['PATH']=str(pathlib.Path(sys.executable).parent)+os.pathsep+(env.get('SYSTEMROOT','C:/Windows')+'/System32' if os.name=='nt' else '/usr/bin:/bin')
  boot='import sys,runpy; sys.path.insert(0,sys.argv.pop(1)); sys.argv.pop(0); runpy.run_path(sys.argv[0],run_name="__main__")'
  subprocess.run([sys.executable,'-I','-S','-B','-u','-c',boot,str(stage/'site'),str(worker),'--runtime',str(stage),'--job',str(job),'--manifest-sha256',digest(stage/'voicevox/manifest.json')],env=env,cwd=job,check=True,timeout=180,stdin=subprocess.DEVNULL)
  wav=job/'dialogue.wav';result=json.loads((job/'result.json').read_text(encoding='utf8'))
  with wave.open(str(wav),'rb') as w:
   if (w.getnchannels(),w.getsampwidth(),w.getframerate())!=(1,2,24000) or w.getnframes()<=0 or result['samples']!=w.getnframes():raise ValueError('VOICEVOX smoke PCM mismatch')
  if result['sha256']!=digest(wav) or [c['styleId'] for c in result['cues']]!=[3,2]:raise ValueError('VOICEVOX smoke result mismatch')
# Official, independently sealed GPU add-on. Never replace the working CPU CORE.
GPU_REPO605='VOICEVOX/onnxruntime-builder';GPU_TAG605='voicevox_onnxruntime-1.23.2'
GPU_DEPS605='VOICEVOX/voicevox_additional_libraries';GPU_DEPS_TAG605='0.3.0'
# Fixed SHA-256 values from the official release asset inventory (2026-07).
VOICE_GPU605={
 'win-x64':((GPU_REPO605,GPU_TAG605,'voicevox_onnxruntime-win-x64-dml-1.23.2.tgz','3dfebc65f6cea5f11e64d36ac4b495f7b96c8e7ba93ddb8290594878054e3790'),(GPU_DEPS605,GPU_DEPS_TAG605,'DirectML-windows-x64.zip','d3968aaf3d38de2ae48d78b8133da40b7efc56c986e190f9f832ad561a6e8641')),
 'linux-x64':((GPU_REPO605,GPU_TAG605,'voicevox_onnxruntime-linux-x64-cuda-1.23.2.tgz','365c87391d9bb151e19b4072983cfe326a4904577f3f70a6f538585f989df735'),(GPU_DEPS605,GPU_DEPS_TAG605,'CUDA-linux-x64.zip','1812b634568c4c7146e39c3046e53c34a57929119e8614f396c817f478981d74')),
}
def voice_gpu_candidate605(rid):
 if rid not in VOICE_GPU605:return False
 try:
  if rid=='linux-x64':
   exe=shutil.which('nvidia-smi');return bool(exe and subprocess.run([exe,'-L'],capture_output=True,check=True,timeout=8).stdout.startswith(b'GPU '))
  exe=pathlib.Path(os.environ.get('SYSTEMROOT','C:/Windows'))/'System32/WindowsPowerShell/v1.0/powershell.exe'
  raw=subprocess.run([str(exe),'-NoProfile','-NonInteractive','-Command','Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }'],capture_output=True,check=True,timeout=15).stdout.decode(errors='replace').lower()
  return any(v in raw for v in ('nvidia','geforce','radeon','amd','intel'))
 except (OSError,subprocess.SubprocessError):return False

def gpu_identity605(rid):return H['hashlib'].sha256(json.dumps(VOICE_GPU605[rid],separators=(',',':')).encode()).hexdigest()
def gpu_lib_name605(rid):return 'voicevox_onnxruntime.dll' if rid=='win-x64' else 'libvoicevox_onnxruntime.so.1.23.2'
def verified_voice_gpu605(root,rid):
 if rid not in VOICE_GPU605:raise ValueError('GPU ABI unsupported')
 target=root/'gpu605'
 if target.is_symlink() or not target.is_dir():raise ValueError('GPU runtime not installed')
 return verify(target,gpu_identity605(rid),gpu_lib_name605(rid))

def smoke_voice_gpu605(cpu,worker,onnx):
 # A real score, not just loading an ORT library. Forced GPU mode is verified
 # by the worker; the canonical PCM and checksum must also be valid.
 with tempfile.TemporaryDirectory(prefix='avs-voice-gpu-probe-') as tmp:
  job=pathlib.Path(tmp);home=job/'home';home.mkdir()
  request={'schema':2,'lines':[{'styleId':3,'text':'あ'}],'speed':1,'pitch':0,'intonation':1,'volume':1,'gapMs':0,'notes':[{'start':0,'length':480,'midi':69,'intensity':80}],'scoreTicks':480}
  (job/'request.json').write_text(json.dumps(request,ensure_ascii=False),encoding='utf8')
  env={k:v for k,v in os.environ.items() if k.upper() in ('SYSTEMROOT','WINDIR','LANG','LC_ALL')};env.update({k:str(home) for k in ('HOME','USERPROFILE','LOCALAPPDATA','APPDATA','TEMP','TMP','TMPDIR')});env['PATH']=str(pathlib.Path(sys.executable).parent)+os.pathsep+(env.get('SYSTEMROOT','C:/Windows')+'/System32' if os.name=='nt' else '/usr/bin:/bin')
  if os.name!='nt':env['LD_LIBRARY_PATH']=str(onnx.parent)
  boot='import sys,runpy; sys.path.insert(0,sys.argv.pop(1)); sys.argv.pop(0); runpy.run_path(sys.argv[0],run_name="__main__")'
  subprocess.run([sys.executable,'-I','-S','-B','-u','-c',boot,str(cpu/'site'),str(worker),'--runtime',str(cpu),'--job',str(job),'--manifest-sha256',digest(cpu/'voicevox/manifest.json'),'--onnx605',str(onnx),'--force-gpu605'],env=env,cwd=job,check=True,timeout=240,stdin=subprocess.DEVNULL)
  wav=job/'dialogue.wav';result=json.loads((job/'result.json').read_text(encoding='utf8'))
  with wave.open(str(wav),'rb') as w:
   if (w.getnchannels(),w.getsampwidth(),w.getframerate(),w.getnframes())!=(1,2,24000,12000) or not any(w.readframes(12000)):raise ValueError('GPU score probe PCM mismatch')
  if result['sha256']!=digest(wav) or result.get('backend605')!='GPU':raise ValueError('GPU inference proof missing')

def install_voice_gpu605(root,rid,worker,cpu):
 if not voice_gpu_candidate605(rid):return False
 target=root/'gpu605'
 try:
  if target.exists() or target.is_symlink():
   smoke_voice_gpu605(cpu,worker,verified_voice_gpu605(root,rid));report('VOICEVOX GPU score probe succeeded');return True
  paths=[acquire(root,*p) for p in VOICE_GPU605[rid]]
  with tempfile.TemporaryDirectory(prefix='.voice-gpu605-',dir=root) as tmp:
   temp=pathlib.Path(tmp);stage=temp/'content';lib=stage/'lib';lib.mkdir(parents=True)
   for i,archive in enumerate(paths):
    unpack=temp/f'archive-{i}';unpack.mkdir();extract(archive,unpack)
    for item in sorted(unpack.rglob('*')):
     if not item.is_file():continue
     name=item.name
     if name.lower().endswith('.dll') or '.so' in name:
      dest=lib/name
      if dest.exists():
       if digest(dest)!=digest(item):raise ValueError('GPU library name collision')
      else:shutil.move(str(item),str(dest))
     elif name.lower().startswith(('license','notice','copying','readme')):
      dest=stage/f'licenses-{i}'/item.relative_to(unpack);dest.parent.mkdir(parents=True,exist_ok=True);shutil.move(str(item),str(dest))
   onnx=lib/gpu_lib_name605(rid)
   if not onnx.is_file():raise ValueError('GPU ONNX library missing')
   smoke_voice_gpu605(cpu,worker,onnx);publish(stage,target,gpu_identity605(rid),onnx)
  report('VOICEVOX GPU score probe succeeded');return True
 except Exception as e:
  report('VOICEVOX GPU setup unavailable; CPU retained: '+str(e)[:400]);return False

def voice(root,rid,worker):
 target=root/VOICE_TAG
 if target.is_symlink():raise ValueError('Invalid runtime directory')
 # Reuse local verified installation without network. Manifest/inventory is
 # checked against the saved official asset identities and smoke is repeated.
 if target.exists():
  plan=json.loads((target/'upstream.json').read_text(encoding='utf8'))
  if not isinstance(plan,list) or len(plan)!=4:raise ValueError('VOICEVOX receipt invalid')
  identity=H['hashlib'].sha256(json.dumps(plan,separators=(',',':')).encode()).hexdigest()
  verify(target,identity,'manifest.json');smoke_voice(target,worker);install_voice_gpu605(root,rid,worker,target);return
 plan=voice_plan(rid);identity=H['hashlib'].sha256(json.dumps(plan,separators=(',',':')).encode()).hexdigest()
 paths=[acquire(root,*p) for p in plan]
 with tempfile.TemporaryDirectory(prefix='.stage-',dir=root) as tmp:
  stage=pathlib.Path(tmp)/'content';stage.mkdir();v=stage/'voicevox';v.mkdir()
  report('Extracting verified runtime')
  for p,d in [(paths[0],stage/'site'),(paths[1],v/'onnx'),(paths[3],v/'dict')]:d.mkdir();extract(p,d)
  shutil.copyfile(paths[2],v/'0.vvm')
  names={'win-x64':['voicevox_onnxruntime.dll'],'linux-x64':['libvoicevox_onnxruntime.so.1.23.2','libvoicevox_onnxruntime.so'],'linux-arm64':['libvoicevox_onnxruntime.so.1.23.2','libvoicevox_onnxruntime.so'],'osx-x64':['libvoicevox_onnxruntime.1.23.2.dylib','libvoicevox_onnxruntime.dylib'],'osx-arm64':['libvoicevox_onnxruntime.1.23.2.dylib','libvoicevox_onnxruntime.dylib']}[rid]
  onnx=None
  for name in names:
   rows=list((v/'onnx').rglob(name))
   if len(rows)>1:raise ValueError('Duplicate ONNX library')
   if rows:onnx=rows[0];break
  if onnx is None:raise ValueError('ONNX library missing')
  dictionary=unique(v/'dict','sys.dic').parent
  manifest=v/'manifest.json';manifest.write_text(json.dumps({'schema':1,'onnxruntime':onnx.relative_to(v).as_posix(),'dictionary':dictionary.relative_to(v).as_posix(),'models':[{'file':'0.vvm','sha256':VVM_SHA,'styles':[2,3],'credit':'VOICEVOX: 四国めたん / ずんだもん','license':'https://voicevox.hiroshiba.jp/term/ / https://github.com/VOICEVOX/voicevox_vvm/releases/tag/0.16.4'}]},ensure_ascii=False),encoding='utf8')
  (stage/'upstream.json').write_text(json.dumps(plan),encoding='utf8');report('VOICEVOX synthesis smoke test');smoke_voice(stage,worker);publish(stage,target,identity,manifest)
 report('VOICEVOX CORE synthesis probe succeeded');install_voice_gpu605(root,rid,worker,target)
if __name__=='__main__':
 root=pathlib.Path(sys.argv[1]).resolve();rid,kind=sys.argv[2:4]
 if rid not in VOICE_RIDS or kind not in ('voicevox','whisper'):raise ValueError('Unsupported runtime or ABI')
 root.mkdir(parents=True,exist_ok=True)
 if kind=='whisper':whisper(root,rid)
 else:voice(root,rid,pathlib.Path(__file__).with_name('voice_worker.py'))
