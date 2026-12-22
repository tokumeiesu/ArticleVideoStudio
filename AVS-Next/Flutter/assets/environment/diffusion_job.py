"""Foundation NativeGeneration383 + StudioLocalImageR102 / recommended model setup.
No external engine server. Verified ABI and explicit CPU / Metal / Vulkan profiles, isolated job process. Desktop CPU / Vulkan / Metal.
"""
import ctypes, uuid, math, json, os, pathlib, re, runpy, shutil, struct, subprocess, sys, tempfile, threading, time, urllib.request, urllib.error, zlib
HERE=pathlib.Path(__file__).resolve().parent
M=runpy.run_path(str(HERE/'runtime_install.py'))
A=runpy.run_path(str(HERE/'aivis_install.py'))
W=runpy.run_path(str(HERE/'whisper_job.py'))
B=runpy.run_path(str(HERE/'inference_budget.py'))
COMMIT='e92e86fb11b3028ac9edaf63d93709801d106b12'
RUNTIME_REVISION=COMMIT+'-graph271-image540'
REMOTE='https://github.com/leejet/stable-diffusion.cpp.git'
CANDIDATES=(('Comfy-Org/stable-diffusion-1.5','v1-5-pruned-emaonly-fp16.safetensors'),('stable-diffusion-v1-5/stable-diffusion-v1-5','v1-5-pruned-emaonly.safetensors'))
RIDS={'win-x64','linux-x64','linux-arm64','osx-x64','osx-arm64'}
LICENSES={'creativeml-openrail-m','openrail'}
ZLIB_SHA='9a93b2b7dfdac77ceba5a558a580e74667dd6fede4585b91eefb60f03b72df23'
ZLIB_URL='https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.gz'
WINDOWS_REVISION=COMMIT+'-graph287-msvc-zlib131-image540'
WINDOWS_VULKAN_REVISION=COMMIT+'-graph288-msvc-vulkan-zlib131-proof539-image540-inventory546-identity548'
WINDOWS_CUDA_REVISION=COMMIT+'-graph302-msvc-cuda12-zlib131-proof539-device541'
LINUX_CUDA_REVISION=COMMIT+'-graph535-linux-cuda12-proof539-device541'
CUDA_DLLS=('cudart64_12.dll','cublas64_12.dll','cublasLt64_12.dll')

def check(stop):
    if stop.is_set():raise RuntimeError('Diffusion cancelled')
def run(args,stop,timeout,env=None,capture=False):
    check(stop)
    # Keep logs on disk: no pipe deadlock during a long build.
    with tempfile.TemporaryFile() as log:
        p=subprocess.Popen([str(x) for x in args],stdin=subprocess.DEVNULL,stdout=log,stderr=subprocess.STDOUT,start_new_session=os.name!='nt',env=env)
        deadline=time.monotonic()+timeout
        try:
            while p.poll() is None:
                check(stop)
                if time.monotonic()>deadline:raise TimeoutError('Diffusion build command timed out')
                time.sleep(.1)
            log.seek(0,2);size=log.tell();log.seek(max(0,size-65536));out=log.read().decode('utf8','replace')
            if p.returncode:raise RuntimeError('Build command failed: '+out[-8192:])
            check(stop)
            if capture:
                if size>65536:raise ValueError('Git output limit')
                return out.strip()
        finally:A['kill_owned'](p)

def library_name(rid):
    if rid not in RIDS:raise ValueError('Unsupported diffusion ABI')
    return 'avs_diffusion.dll' if rid=='win-x64' else 'libavs_diffusion.dylib' if rid.startswith('osx-') else 'libavs_diffusion.so'
def profile_revision(rid,backend):
    if rid not in RIDS or not (backend=='cpu' or backend=='metal' and rid.startswith('osx-') or backend=='vulkan' and (rid.startswith('linux-') or rid=='win-x64') or backend=='cuda' and rid in ('win-x64','linux-x64')):raise ValueError('Unsupported diffusion backend profile')
    if rid=='linux-x64' and backend=='cuda':return LINUX_CUDA_REVISION
    return ({'cpu':WINDOWS_REVISION,'vulkan':WINDOWS_VULKAN_REVISION,'cuda':WINDOWS_CUDA_REVISION}[backend]) if rid=='win-x64' else RUNTIME_REVISION if backend=='cpu' else COMMIT+'-graph539-proof-'+backend+'-image540-inventory546'+('-identity548' if backend=='vulkan' else '-identity549')
def runtime(root,rid,backend='cpu'):
    revision=profile_revision(rid,backend);target=root/revision
    if target.is_symlink():raise ValueError('Runtime link')
    lib=M['verify'](target,revision,library_name(rid))
    if rid=='win-x64':validate_pe(lib)
    return lib

def select_backend(native,backend,device=None):
    out=ctypes.create_string_buffer(64)
    if backend not in ('cpu','metal','vulkan','cuda'):raise ValueError('Unsupported backend')
    if device is not None and (backend not in ('metal','vulkan','cuda') or not isinstance(device,str) or len(device)>16 or not re.fullmatch(backend+(r'[0-9]*' if backend=='metal' else r'[0-9]+'),device,re.I)):raise ValueError('Explicit device does not match configured GPU backend')
    if native.avs_diffusion_e11_backend((device or ('cuda0' if backend=='cuda' else backend)).encode('ascii'),out,len(out))!=0:raise ValueError('Requested backend unavailable: '+(device or backend))
    value=out.value
    if backend=='cpu':valid=value==b'cpu'
    else:valid=len(value)<=16 and re.fullmatch({'metal':rb'metal[0-9]*','vulkan':rb'vulkan[0-9]+','cuda':rb'cuda[0-9]+'}[backend],value,re.I) is not None
    if not valid or (backend=='cuda' and value.decode("ascii").lower()!=(device or "cuda0").lower()) or (device is not None and value.decode("ascii").lower()!=device.lower()):raise ValueError('Unexpected backend: '+backend)
    return value

def load(lib,backend='cpu'):
    if backend=='cuda' and os.name=='nt':
        # All local CUDA DLLs were copied from the approved SDK and inventoried.
        for name in CUDA_DLLS:validate_pe(lib.parent/name)
    d=ctypes.CDLL(str(lib));d.avs_diffusion_e11_abi.restype=ctypes.c_int
    if d.avs_diffusion_e11_abi()!=11003:raise ValueError('Diffusion ABI mismatch')
    d.avs_diffusion_graph_abi.restype=ctypes.c_int
    if d.avs_diffusion_graph_abi()!=1:raise ValueError('Diffusion graph ABI mismatch')
    d.avs_diffusion_e11_backend.argtypes=[ctypes.c_char_p,ctypes.c_char_p,ctypes.c_int];d.avs_diffusion_e11_backend.restype=ctypes.c_int
    select_backend(d,backend)
    return d

def graphics_inventory546(lib,backend):
    if backend not in ('vulkan','metal'):raise ValueError('Unsupported graphics inventory backend')
    native=load(lib,backend);fn=native.avs_diffusion_inventory546
    fn.argtypes=[ctypes.c_char_p,ctypes.c_char_p,ctypes.c_int];fn.restype=ctypes.c_int
    out=ctypes.create_string_buffer(16384)
    if fn(backend.encode('ascii'),out,len(out))!=0:raise ValueError('GPU inventory unavailable')
    rows=[];seen=set()
    for line in out.value.decode('ascii').splitlines():
        name,kind,free,total=line.split('\t');key=name.lower()
        if len(name)>16 or not re.fullmatch(backend+(r'[0-9]*' if backend=='metal' else r'[0-9]+'),key) or key in seen or kind not in ('shared','gpu'):raise ValueError('Invalid GPU inventory')
        free,total=int(free),int(total)
        if not 0<=free<=total<=2**50:raise ValueError('Invalid GPU memory sample')
        seen.add(key);rows.append(dict(name=name,kind=kind,free=free if total else None,total=total or None))
    if not 1<=len(rows)<=128:raise ValueError('GPU inventory size')
    return rows

def vulkan_identity548(lib):
    native=load(lib,'vulkan');fn=getattr(native,'avs_diffusion_identity548',None)
    if fn is None:return {}
    fn.argtypes=[ctypes.c_char_p,ctypes.c_char_p,ctypes.c_int];fn.restype=ctypes.c_int
    out=ctypes.create_string_buffer(16384)
    if fn(b'vulkan',out,len(out))!=0:raise ValueError('Vulkan identity query failed')
    rows={};seen=set()
    for line in out.value.decode('ascii').splitlines():
        name,identity=line.split('\t');name=name.lower()
        if not re.fullmatch(r'vulkan[0-9]{1,9}',name) or not re.fullmatch(r'[0-9a-f]{32}',identity) or identity=='0'*32 or name in rows or identity in seen:raise ValueError('Ambiguous Vulkan physical identity')
        rows[name]=identity;seen.add(identity)
    return rows

def resolve_vulkan548(lib,identity):
    if not isinstance(identity,str) or not re.fullmatch(r'[0-9a-f]{32}',identity) or identity=='0'*32:raise ValueError('Invalid Vulkan UUID')
    ids=vulkan_identity548(lib);rows=graphics_inventory546(lib,'vulkan')
    matches=[r['name'] for r in rows if ids.get(r['name'].lower())==identity]
    if len(matches)!=1:raise ValueError('Saved Vulkan GPU unavailable or ambiguous; select again')
    return matches[0]

def valid_metal_identity549(identity):
    return isinstance(identity,str) and re.fullmatch(r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}:[0-9a-f]{16}',identity) is not None and identity[:36]!='00000000-0000-0000-0000-000000000000' and identity[-16:]!='0'*16

def metal_identity549(lib):
    native=load(lib,'metal');fn=getattr(native,'avs_diffusion_metal_identity549',None)
    if fn is None:return {}
    fn.argtypes=[ctypes.c_char_p,ctypes.c_int];fn.restype=ctypes.c_int
    out=ctypes.create_string_buffer(256)
    if fn(out,len(out))!=0:raise ValueError('Metal identity query failed')
    if not out.value:return {}
    name,identity=out.value.decode('ascii').strip().split('\t');name=name.lower()
    if not re.fullmatch(r'metal[0-9]*',name) or not valid_metal_identity549(identity):raise ValueError('Invalid Metal boot identity')
    return {name:identity}

def resolve_metal549(lib,identity):
    if not valid_metal_identity549(identity):raise ValueError('Invalid Metal boot identity')
    ids=metal_identity549(lib);rows=graphics_inventory546(lib,'metal')
    matches=[r['name'] for r in rows if ids.get(r['name'].lower())==identity]
    if len(rows)!=1 or len(matches)!=1:raise ValueError('Saved Metal GPU unavailable, changed, or OS restarted; select again')
    return matches[0]

def graphics_inventory548(lib,backend):
    rows=graphics_inventory546(lib,backend)
    ids=vulkan_identity548(lib) if backend=='vulkan' else metal_identity549(lib) if len(rows)==1 else {}
    key='uuid' if backend=='vulkan' else 'metal_boot_id'
    return [r|({key:ids[r['name'].lower()]} if r['name'].lower() in ids else {}) for r in rows]

def windows_zlib(root,work,stop):
    # Reuse Foundation fixed-artifact acquisition / safe extraction. Static link,
    # no arbitrary package-manager PATH or unverified zlib DLL at runtime.
    cache=root/'downloads';cache.mkdir(exist_ok=True)
    archive=cache/(ZLIB_SHA+'-zlib-1.3.1.tar.gz')
    M['fetch'](ZLIB_URL,ZLIB_SHA,archive,stop)
    dest=work/'zlib';dest.mkdir();M['extract'](archive,dest);check(stop)
    source=dest/'zlib-1.3.1'
    if not (source/'zlib.h').is_file() or not (source/'zconf.h').is_file():raise ValueError('Missing pinned zlib source')
    return source

def windows_vulkan_sdk(glslc):
    # Same SDK root for headers, link library and executable, no PATH mixing.
    p=pathlib.Path(glslc)
    if not p.is_absolute() or p.name.lower()!='glslc.exe' or p.parent.name.lower()!='bin':raise ValueError('Invalid approved Vulkan shader compiler')
    root=p.parent.parent
    for f in (p,root/'Include/vulkan/vulkan.h',root/'Lib/vulkan-1.lib'):
        if not f.is_file():raise ValueError('Incomplete approved Vulkan SDK: '+str(f))
    return root

def windows_cuda_sdk(nvcc):
    p=pathlib.Path(nvcc)
    if not p.is_absolute() or p.name.lower()!='nvcc.exe' or p.parent.name.lower()!='bin':raise ValueError('Invalid approved CUDA compiler')
    root=p.parent.parent
    if root.name.lower() not in ('v12.8','v12.9'):raise ValueError('CUDA 12.8/12.9 required')
    for f in (p,root/'include/cuda.h',root/'lib/x64/cudart.lib',root/'lib/x64/cublas.lib',*(root/'bin'/name for name in CUDA_DLLS)):
        if not f.is_file() or f.is_symlink():raise ValueError('Incomplete approved CUDA SDK: '+str(f))
    return root

def linux_cuda_sdk(nvcc):
    p=pathlib.Path(nvcc)
    if not p.is_absolute() or p.name!='nvcc' or not p.is_file():raise ValueError('Approved Linux CUDA compiler required')
    p=p.resolve();root=p.parent.parent
    if p.parent.name!='bin' or not (root/'include/cuda.h').is_file():raise ValueError('Incomplete Linux CUDA Toolkit (use official toolkit installation)')
    return root,p

CUDA_ARCHES=(75,80,86,87,89,90,100,101,120,121)

def cuda_inventory(*,detailed=False):
    # CUDA ordinals need not equal NVML indices. Join by physical GPU UUID;
    # fail closed for visibility overrides, MIG/unmapped devices or ambiguous UUIDs.
    if (os.name!='nt' and sys.platform!='linux') or any(k in os.environ for k in ('CUDA_VISIBLE_DEVICES','GGML_CUDA_VISIBLE_DEVICES','CUDA_DEVICE_ORDER')):raise ValueError('CUDA requires desktop without visibility overrides')
    if os.name=='nt':
        system=pathlib.Path(os.environ['SystemRoot'])/'System32'
        if not system.is_absolute():raise ValueError('System32 path required')
        driver=ctypes.CDLL(str(system/'nvcuda.dll'));n=ctypes.CDLL(str(system/'nvml.dll'))
    else:driver=ctypes.CDLL('libcuda.so.1');n=ctypes.CDLL('libnvidia-ml.so.1')
    U=ctypes.c_uint;I=ctypes.c_int;P=ctypes.c_void_p
    class Memory(ctypes.Structure):_fields_=[('total',ctypes.c_ulonglong),('free',ctypes.c_ulonglong),('used',ctypes.c_ulonglong)]
    class UUID(ctypes.Structure):_fields_=[('bytes',ctypes.c_ubyte*16)]
    def call(lib,name,types,*args):
        f=getattr(lib,name);f.argtypes=types;f.restype=I
        if f(*args)!=0:raise RuntimeError(name+' failed')
    call(driver,'cuInit',[U],0)
    count=I();call(driver,'cuDeviceGetCount',[ctypes.POINTER(I)],ctypes.byref(count))
    if not 1<=count.value<=128:raise ValueError('Invalid CUDA device count')
    call(n,'nvmlInit_v2',[])
    try:
        rows=[];seen=set()
        for ordinal in range(count.value):
            dev=I();uid=UUID();handle=P();major=I();minor=I();mem=Memory()
            call(driver,'cuDeviceGet',[ctypes.POINTER(I),I],ctypes.byref(dev),ordinal)
            call(driver,'cuDeviceGetUuid_v2',[ctypes.POINTER(UUID),I],ctypes.byref(uid),dev)
            identity='GPU-'+str(uuid.UUID(bytes=bytes(uid.bytes)))
            if identity in seen:raise ValueError('Ambiguous CUDA UUID')
            seen.add(identity)
            call(n,'nvmlDeviceGetHandleByUUID',[ctypes.c_char_p,ctypes.POINTER(P)],identity.encode('ascii'),ctypes.byref(handle))
            call(n,'nvmlDeviceGetCudaComputeCapability',[P,ctypes.POINTER(I),ctypes.POINTER(I)],handle,ctypes.byref(major),ctypes.byref(minor))
            call(n,'nvmlDeviceGetMemoryInfo',[P,ctypes.POINTER(Memory)],handle,ctypes.byref(mem))
            arch=major.value*10+minor.value
            if arch not in CUDA_ARCHES or not 0<=mem.free<=mem.total or mem.total==0:raise ValueError('Unsupported CUDA architecture or memory sample')
            rows.append(dict(ordinal=ordinal,uuid=identity,arch=arch,free=mem.free,total=mem.total) if detailed else (arch,mem.free,mem.total))
        return rows
    finally:call(n,'nvmlShutdown',[])

def cuda_sample(device=None):
    name=device or 'cuda0'
    if not isinstance(name,str) or len(name)>16 or not re.fullmatch(r'cuda(0|[1-9][0-9]*)',name,re.I):raise ValueError('Invalid CUDA device ordinal')
    rows=cuda_inventory();ordinal=int(name[4:])
    if ordinal>=len(rows):raise ValueError('CUDA device unavailable')
    return rows[ordinal]

def cuda_device_by_uuid(identity):
    # Persist physical identity, not the ordinal returned by a previous probe.
    if not isinstance(identity,str) or not re.fullmatch(r'GPU-[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}',identity):raise ValueError('Invalid CUDA GPU UUID')
    matches=[row for row in cuda_inventory(detailed=True) if row['uuid']==identity]
    if len(matches)!=1:raise ValueError('Selected CUDA GPU is no longer available')
    row=matches[0];return 'cuda'+str(row['ordinal']),(row['arch'],row['free'],row['total'])

def cuda_architectures():return tuple(sorted({row[0] for row in cuda_inventory()}))

def cuda_arch_list(value):
    values=(value,) if type(value) is int else value
    if not isinstance(values,(list,tuple)) or not values or any(type(a) is not int or a not in CUDA_ARCHES for a in values) or list(values)!=sorted(set(values)):raise ValueError('Invalid CUDA architectures')
    return list(values)

def cuda_guard(model_bytes,sample):
    # Same conservative estimate as Foundation StudioGpuImageR140j7a4.Estimate.
    if not 16<=model_bytes:raise ValueError('CUDA model size')
    arch,free,total=sample
    need=model_bytes+2048*1024**2
    if not 0<=free<=total:raise ValueError('CUDA device memory sample invalid')
    if free-max(256*B['MIB'],(free+9)//10)-256*B['MIB']<need:print('CUDA estimated VRAM insufficient; attempting runtime load',flush=True)
    return arch

def check_cuda_arch(lib,arch):
    record=lib.parent/'cuda-arch.json'
    if record.is_symlink() or record.stat().st_size>512:raise ValueError('Invalid CUDA architecture record')
    data=json.loads(record.read_text(encoding='utf8'))
    if not isinstance(data,dict) or set(data)!={'architectures'}:raise ValueError('CUDA GPU architecture record changed; rebuild runtime')
    if not set(cuda_arch_list(arch)).issubset(cuda_arch_list(data['architectures'])):raise ValueError('CUDA GPU architecture changed; rebuild runtime')

def configure_args(cmake,src,build,rid,backend,cc=None,cxx=None,zlib=None,vulkan_sdk=None,cuda_sdk=None,cuda_arch=None):
    args=[cmake,'-S',HERE/'diffusion','-B',build,'-DCMAKE_BUILD_TYPE=Release','-DAVS_SD_SOURCE='+str(src),'-DAVS_DIFFUSION_METAL='+('ON' if backend=='metal' else 'OFF'),'-DAVS_DIFFUSION_VULKAN='+('ON' if backend=='vulkan' else 'OFF')]
    if rid=='win-x64':
        if backend not in ('cpu','vulkan','cuda') or zlib is None:raise ValueError('Windows diffusion requires pinned zlib')
        args+=['-G','Visual Studio 17 2022','-A','x64','-DAVS_ZLIB_SOURCE='+str(zlib)]
        if backend=='vulkan':
            if vulkan_sdk is None:raise ValueError('Windows Vulkan requires approved SDK')
            args+=['-DAVS_VULKAN_SDK='+str(vulkan_sdk)]
        if backend=='cuda':
            if cuda_sdk is None or cuda_arch is None:raise ValueError('CUDA requires approved toolkit and device architecture')
            args+=['-T','cuda='+str(cuda_sdk),'-DCUDAToolkit_ROOT='+str(cuda_sdk),'-DCMAKE_CUDA_ARCHITECTURES='+';'.join(map(str,cuda_arch_list(cuda_arch))),'-DAVS_DIFFUSION_CUDA=ON']
        return args
    if not cc or not cxx:raise ValueError('Missing C/C++ tools')
    args+=['-DCMAKE_C_COMPILER='+cc,'-DCMAKE_CXX_COMPILER='+cxx]
    if backend=='cuda':
        if rid!='linux-x64' or cuda_sdk is None or cuda_arch is None:raise ValueError('Linux CUDA requires approved toolkit and device architecture')
        args+=['-DCUDAToolkit_ROOT='+str(cuda_sdk),'-DCMAKE_CUDA_ARCHITECTURES='+';'.join(map(str,cuda_arch_list(cuda_arch))),'-DAVS_DIFFUSION_CUDA=ON']
    return args

def validate_pe(path):
    # Verify actual PE32+ x64 DLL, not a renamed ELF, executable or ARM binary.
    with path.open('rb') as f:
        head=f.read(64)
        if len(head)!=64 or head[:2]!=b'MZ':raise ValueError('Invalid Windows DLL')
        offset=struct.unpack_from('<I',head,60)[0]
        if not 64<=offset<=min(path.stat().st_size-26,1024**2):raise ValueError('Invalid PE offset')
        f.seek(offset);header=f.read(26)
        if len(header)!=26 or header[:4]!=b'PE\0\0' or struct.unpack_from('<H',header,4)[0]!=0x8664 or not struct.unpack_from('<H',header,22)[0]&0x2000 or struct.unpack_from('<H',header,24)[0]!=0x20b:raise ValueError('Wrong Windows x64 DLL ABI')

def probe_staged(lib,rid,backend,stop):
    if rid=='win-x64' or backend=='cuda':
        if rid=='win-x64':validate_pe(lib)
        # A live Windows ctypes DLL handle prevents moving/deleting its file.
        # Probe in a separate process, then verify exit before publication.
        run([sys.executable,'-I','-S','-B',HERE/'diffusion_job.py','--probe',lib,backend],stop,60)
    elif backend in ('metal','vulkan'):graphics_inventory548(lib,backend)
    else:load(lib,backend)
    check(stop)

# A pending marker is written before the first rename. A process interruption
# is recovered under the caller's existing diffusion install.lock, with no
# paths accepted from the marker. This is not a power-loss durability guarantee.
REPAIR_MARKER='pending303.json'
def repair_kind(path):
    if path.is_symlink() or getattr(path,'is_junction',lambda:False)():raise ValueError('CUDA repair link')
    if not path.exists():return 'missing'
    if path.is_dir():return 'dir'
    if path.is_file():return 'file'
    raise ValueError('CUDA repair unexpected file type')

def repair_state(root,backup):
    if repair_kind(backup)!='dir' or backup.parent!=root or not backup.name.startswith('.cuda-repair-backup-'):raise ValueError('CUDA repair backup path')
    marker=backup/REPAIR_MARKER
    if repair_kind(marker)!='file' or marker.stat().st_size>512:raise ValueError('CUDA repair journal')
    state=json.loads(marker.read_text(encoding='utf8'))
    if not isinstance(state,dict) or set(state)!={'schema','runtime','selection','revision'} or type(state['schema']) is not int or state['schema']!=541 or state['revision'] not in (WINDOWS_CUDA_REVISION,LINUX_CUDA_REVISION) or any(type(state[k]) is not bool for k in ('runtime','selection')):raise ValueError('CUDA repair journal invalid')
    return state

def restore_cuda_repair(root,backup):
    state=repair_state(root,backup)
    # Preflight BOTH members before touching either. A restored member has no
    # old copy left; an interrupted replacement is retained, never deleted.
    rows=[]
    for key,name,kind in [('runtime',state['revision'],'dir'),('selection','python.json','file')]:
        target=root/name;old=backup/('runtime' if key=='runtime' else name);displaced=backup/('interrupted-'+key)
        t,o,d=map(repair_kind,(target,old,displaced))
        if any(v not in ('missing',kind) for v in (t,o,d)):raise ValueError('CUDA repair member type')
        if state[key]:
            if o=='missing' and t=='missing':raise ValueError('CUDA repair lost original')
            if o!='missing' and t!='missing' and d!='missing':raise ValueError('CUDA repair ambiguous replacement')
        elif o!='missing' or (t!='missing' and d!='missing'):raise ValueError('CUDA repair ambiguous new member')
        rows.append((state[key],target,old,displaced,t,o))
    for had,target,old,displaced,t,o in rows:
        if (o!='missing' or not had) and t!='missing':target.rename(displaced)
        if o!='missing':old.rename(target)
    (backup/REPAIR_MARKER).unlink()
    print('Step CUDA interrupted repair rolled back; previous selection restored if present',flush=True)

def recover_cuda_repair(root):
    pending=[]
    for backup in root.glob('.cuda-repair-backup-*'):
        if repair_kind(backup)!='dir':raise ValueError('CUDA repair backup type')
        if repair_kind(backup/REPAIR_MARKER)!='missing':pending.append(backup)
    if len(pending)>1:raise ValueError('Multiple pending CUDA repairs; preserve all backups')
    if pending:restore_cuda_repair(root,pending[0])

def publish_cuda_repair(root,candidate,target,stop):
    if target not in (root/WINDOWS_CUDA_REVISION,root/LINUX_CUDA_REVISION):raise ValueError('CUDA repair target')
    revision=target.name;name='avs_diffusion.dll' if revision==WINDOWS_CUDA_REVISION else 'libavs_diffusion.so'
    selection=root/'python.json';t,o=repair_kind(target),repair_kind(selection)
    if t not in ('missing','dir') or o not in ('missing','file'):raise ValueError('CUDA repair existing type')
    backup=pathlib.Path(tempfile.mkdtemp(prefix='.cuda-repair-backup-',dir=root))
    marker=backup/REPAIR_MARKER;tmp=backup/'journal.tmp'
    with tmp.open('x',encoding='utf8') as f:
        json.dump(dict(schema=541,revision=revision,runtime=t=='dir',selection=o=='file'),f);f.flush();os.fsync(f.fileno())
    tmp.replace(marker)
    try:
        check(stop)
        if t=='dir':target.rename(backup/'runtime')
        if o=='file':selection.rename(backup/'python.json')
        candidate.rename(target)
        M['verify'](target,revision,name);check(stop)
        marker.unlink() # commit: previous files retained, model probe still needed
    except BaseException:
        restore_cuda_repair(root,backup)
        raise

def install(root,rid,stop,backend='cpu',repair=False):
    name=library_name(rid);revision=profile_revision(rid,backend);root.mkdir(parents=True,exist_ok=True);target=root/revision
    if repair and backend!='cuda':raise ValueError('CUDA repair profile required')
    if backend=='cuda':recover_cuda_repair(root)
    if target.is_symlink():raise ValueError('Runtime link')
    if target.exists() and not repair:
        lib=runtime(root,rid,backend)
        if backend=='cuda':check_cuda_arch(lib,cuda_architectures())
        probe_staged(lib,rid,backend,stop);return
    git,cmake=[M['build_tool'](x) for x in ('git','cmake')]
    cc,cxx=(None,None) if rid=='win-x64' else [M['build_tool'](x) for x in ('cc','c++')]
    env={k:v for k,v in os.environ.items() if not k.startswith('GIT_') and k not in ('CMAKE_PREFIX_PATH','CMAKE_TOOLCHAIN_FILE','CC','CXX')}
    env.update(GIT_CONFIG_NOSYSTEM='1',GIT_CONFIG_GLOBAL=os.devnull,GIT_TERMINAL_PROMPT='0')
    if cc:env.update(CC=cc,CXX=cxx)
    sdk=None;cuda_sdk=None;cuda_arch=None
    if rid=='win-x64' and backend=='vulkan':
        sdk=windows_vulkan_sdk(M['build_tool']('glslc'))
        # The parent process may predate installation. Supply the actual SDK
        # explicitly to upstream CMake, rather than requiring a restart.
        env['VULKAN_SDK']=str(sdk)
        env['PATH']=str(sdk/'Bin')+os.pathsep+env.get('PATH','')
    if backend=='cuda':
        if rid=='win-x64':
            cuda_sdk=windows_cuda_sdk(M['build_tool']('nvcc'));nvcc=cuda_sdk/'bin/nvcc.exe'
        else:cuda_sdk,nvcc=linux_cuda_sdk(M['build_tool']('nvcc'))
        cuda_arch=cuda_architectures()
        env['CUDA_PATH']=str(cuda_sdk);env['CUDACXX']=str(nvcc)
        env['PATH']=str(cuda_sdk/'bin')+os.pathsep+env.get('PATH','')
        version=run([nvcc,'--version'],stop,30,env,True)
        if not re.search(r'release 12\.(8|9),',version):raise ValueError('Unexpected CUDA compiler version')
        supported=run([nvcc,'--list-gpu-arch'],stop,30,env,True)
        if any('compute_'+str(arch) not in supported.split() for arch in cuda_arch):raise ValueError('CUDA compiler does not support detected GPU')
    with tempfile.TemporaryDirectory(prefix='.stage-',dir=root) as tmp:
        work=pathlib.Path(tmp);src=work/'src';build=work/'build';stage=work/'content';stage.mkdir()
        hooks=work/'empty-hooks';hooks.mkdir();config=work/'empty-gitconfig';config.touch()
        env['GIT_CONFIG_GLOBAL']=str(config)
        args=[git,'-c','core.hooksPath='+str(hooks),'-c','protocol.allow=never','-c','protocol.https.allow=always','-c','protocol.file.allow=never','-c','protocol.ext.allow=never','-c','http.followRedirects=false']
        print('Cloning fixed diffusion source',flush=True)
        run([*args,'init',src],stop,30,env)
        run([*args,'-C',src,'remote','add','origin',REMOTE],stop,30,env)
        run([*args,'-C',src,'fetch','--depth=1','--no-tags',REMOTE,COMMIT],stop,900,env)
        if run([*args,'-C',src,'rev-parse','FETCH_HEAD'],stop,30,env,True)!=COMMIT:raise ValueError('Source commit mismatch')
        run([*args,'-C',src,'checkout','--detach',COMMIT],stop,120,env)
        run([*args,'-C',src,'submodule','update','--init','--recursive','--depth=1'],stop,900,env)
        # git status leading space is significant; use --porcelain for source and
        # inspect each submodule's raw status via separate command output.
        if run([*args,'-C',src,'rev-parse','HEAD'],stop,30,env,True)!=COMMIT or run([*args,'-C',src,'status','--porcelain','--untracked-files=all','--ignore-submodules=none'],stop,30,env,True):raise ValueError('Dirty or mismatched pinned source')
        rows=run([*args,'-C',src,'submodule','status','--recursive'],stop,60,env,True).splitlines()
        if any(row.lstrip().startswith(('-', '+','U')) for row in rows):raise ValueError('Unverified submodule')
        zlib_source=windows_zlib(root,work,stop) if rid=='win-x64' else None
        print('Building diffusion '+backend+' bridge',flush=True)
        run(configure_args(cmake,src,build,rid,backend,cc,cxx,zlib_source,sdk,cuda_sdk,cuda_arch)+['-DGIT_EXECUTABLE='+git],stop,180,env)
        run([cmake,'--build',build,'--config','Release','--target','avs_diffusion','--parallel',str(min(4,os.cpu_count() or 1))],stop,2700,env)
        lib=stage/name;shutil.copy2(M['unique'](build,name),lib)
        if backend=='cuda':
            (stage/'cuda-arch.json').write_text(json.dumps({'architectures':list(cuda_arch)}),encoding='utf8')
            if rid=='win-x64':
                for dll in CUDA_DLLS:
                    srcdll=cuda_sdk/'bin'/dll;validate_pe(srcdll);shutil.copy2(srcdll,stage/dll)
        probe_staged(lib,rid,backend,stop)
        if not repair:
            M['publish'](stage,target,revision,lib);return
        # Publish a fully verified replacement first. The previous runtime and
        # model-admission record remain intact until the replacement passes.
        candidate=work/'verified';M['publish'](stage,candidate,revision,lib)
        M['verify'](candidate,revision,name);check(stop)
        publish_cuda_repair(root,candidate,target,stop)
        # Retain previous bytes for manual recovery; model cache is untouched.
        # python.json is deliberately absent: model generation must be re-probed.
        print('Step CUDA repair ready; repeat model setup',flush=True)

def validate(m):
    if m.get('source')=='local':
        if set(m)!={'source','file','size','sha'} or not isinstance(m['file'],str) or not m['file'].lower().endswith('.safetensors') or not re.fullmatch('[0-9a-f]{64}',m['sha']) or type(m['size']) is not int or m['size']<16:raise ValueError('Invalid local checkpoint')
        return m
    if (m['repo'],m['file']) not in CANDIDATES or m['license'] not in LICENSES or not re.fullmatch('[0-9a-f]{40}',m['revision']) or not re.fullmatch('[0-9a-f]{64}',m['sha']) or type(m['size']) is not int or not 16<=m['size']:raise ValueError('Unsupported SD checkpoint descriptor')
    return m

def descriptor(raw,repo,file):
    d=json.loads(raw)
    if d.get('id')!=repo or d.get('private',False) is not False or d.get('gated',False) not in (False,None) or d.get('disabled',False) is not False:raise ValueError('Non-public checkpoint repository')
    rows=[r for r in d['siblings'] if r.get('rfilename')==file]
    if len(rows)!=1:raise ValueError('Missing exact checkpoint')
    f=rows[0]['lfs'];return validate(dict(repo=repo,file=file,revision=d['sha'].lower(),sha=f['sha256'].lower(),size=f['size'],license=d.get('cardData',{}).get('license')))

def discover(stop,alias=None):
    if alias is not None and alias not in {f for _,f in CANDIDATES}:raise ValueError("Unsupported graph checkpoint alias")
    errors=[]
    for repo,file in CANDIDATES:
        if alias is not None and file!=alias:continue
        check(stop)
        try:
            req=urllib.request.Request('https://huggingface.co/api/models/'+repo+'?blobs=true',headers={'User-Agent':'AVS-Next','Accept-Encoding':'identity'})
            with urllib.request.build_opener(M['NoRedirect']()).open(req,timeout=30) as r:raw=r.read(8*1024**2+1)
            if len(raw)>8*1024**2:raise ValueError('Metadata limit')
            return descriptor(raw,repo,file)
        except (ValueError,KeyError,TypeError,OSError) as e:errors.append(str(e))
    raise ValueError('SD checkpoint unavailable: '+' / '.join(errors))
def read_json(p,limit=32768):
    if p.is_symlink() or not p.is_file() or p.stat().st_size>limit:raise ValueError('Invalid JSON record')
    return json.loads(p.read_text(encoding='utf8'))
def model_path(root,m):return root/(validate(m)['sha']+'.safetensors')
def header(p):
    with p.open('rb') as f:
        length=struct.unpack('<Q',f.read(8))[0]
        if not 2<=length<=100_000_000 or length>p.stat().st_size-8 or f.read(1)!=b'{':raise ValueError('Invalid safetensors header')
def verify_model(root,m):
    p=model_path(root,m)
    if p.is_symlink() or not p.is_file() or p.stat().st_size!=m['size'] or M['digest'](p)!=m['sha']:raise ValueError('Checkpoint integrity mismatch')
    header(p);return p
def acquire(root,m,stop):
    root.mkdir(parents=True,exist_ok=True);p=model_path(root,m);size,sha=m['size'],m['sha']
    if p.exists() or p.is_symlink():
        # Only this approved setup path may repair a corrupt cached checkpoint.
        # Never overwrite a symlink or non-regular file. Retain the old bytes.
        if p.is_symlink() or not p.is_file():raise ValueError('Invalid checkpoint cache entry')
        try:return verify_model(root,m)
        except ValueError:
            check(stop);p.rename(p.with_name(p.name+'.corrupt-'+str(time.time_ns())))
    part=p.with_suffix('.safetensors.part')
    if part.is_symlink() or part.exists() and not part.is_file():raise ValueError('Invalid partial checkpoint')
    offset=part.stat().st_size if part.exists() else 0
    if offset>size:part.unlink();offset=0
    if offset<size:
        url=f"https://huggingface.co/{m['repo']}/resolve/{m['revision']}/{m['file']}"
        req=urllib.request.Request(url,headers={'User-Agent':'AVS-Next','Accept-Encoding':'identity',**({'Range':f'bytes={offset}-'} if offset else {})})
        try:r=urllib.request.build_opener(W['ModelRedirect'](url)).open(req,timeout=30)
        except urllib.error.HTTPError as e:
            if e.code==416 and offset:part.unlink(missing_ok=True)
            raise
        with r:
            if r.status==206:
                if r.headers.get('Content-Range')!=f'bytes {offset}-{size-1}/{size}':raise ValueError('Checkpoint range mismatch')
            elif r.status==200:offset=0
            else:raise ValueError('Checkpoint HTTP status')
            if int(r.headers.get('Content-Length',size-offset))!=size-offset:raise ValueError('Checkpoint response length')
            with part.open('ab' if offset else 'wb') as f:
                n=offset;last=-1
                while True:
                    check(stop);b=r.read(1024**2)
                    if not b:break
                    n+=len(b)
                    if n>size:raise ValueError('Checkpoint too large')
                    f.write(b);pct=n*100//size
                    if pct!=last:print(f'Download {pct}%',flush=True);last=pct
            if n!=size:raise IOError('Incomplete checkpoint; retry to resume')
    check(stop)
    if part.stat().st_size!=size or M['digest'](part)!=sha:part.unlink(missing_ok=True);raise ValueError('Checkpoint SHA-256 mismatch')
    header(part);part.replace(p);return p

def request(d,video=False):
    base={'prompt','negative','width','height','steps','seed'}
    if not isinstance(d,dict) or set(d) not in (base,base|{'model','cfg','sampler','scheduler'}):raise ValueError('Invalid diffusion request fields')
    if 'model' in d:
        if d['model'] not in {f for _,f in CANDIDATES}:raise ValueError('Unsupported graph checkpoint alias')
        if type(d['cfg']) not in (int,float) or not math.isfinite(d['cfg']) or not 1<=d['cfg']<=20 or d['sampler'] not in ('euler','euler_a') or d['scheduler'] not in ('discrete','karras'):raise ValueError('Invalid graph sampling options')
    for k in ('prompt','negative'):
        if not isinstance(d[k],str) or len(d[k].encode('utf8'))>8192 or any(c in d[k] for c in '\0<>[]'):raise ValueError('Prompt unsupported')
    if not d['prompt'].strip():raise ValueError('Empty prompt')
    if any(type(d[k]) is not int for k in ('width','height','steps','seed')) or any(not 256<=d[k]<=(512 if video else 1024) or d[k]%64 for k in ('width','height')) or not 1<=d['steps']<=(30 if video else 60) or not 0<=d['seed']<2**63:raise ValueError('Unsupported image options')
    return d

def png_check(p,w,h):
    if p.is_symlink() or p.stat().st_size>4*1024**2:raise ValueError('PNG output limit')
    data=p.read_bytes()
    if data[:8]!=b'\x89PNG\r\n\x1a\n' or data[12:16]!=b'IHDR' or struct.unpack('>II',data[16:24])!=(w,h):raise ValueError('Invalid PNG dimensions')
    pos=8;parts=[];ended=False
    while pos<len(data):
        n=struct.unpack_from('>I',data,pos)[0];kind=data[pos+4:pos+8];payload=data[pos+8:pos+8+n]
        if pos+12+n>len(data) or zlib.crc32(kind+payload)!=struct.unpack_from('>I',data,pos+8+n)[0]:raise ValueError('PNG CRC')
        if kind==b'IDAT':parts.append(payload)
        pos+=12+n
        if kind==b'IEND':ended=True;break
    if not ended or pos!=len(data) or not parts:raise ValueError('Incomplete PNG')
    dec=zlib.decompressobj();raw=dec.decompress(b''.join(parts),(w*3+1)*h+1)
    if not dec.eof or dec.unused_data or len(raw)!=(w*3+1)*h or data[24:29]!=b'\x08\x02\x00\x00\x00':raise ValueError('Unexpected PNG layout')

def available_memory():
    return B['available_memory']()
def memory_guard(model_bytes,budget):
    B['advisory']('image',model_bytes)

def video_request(d):
    if not isinstance(d,dict) or set(d)!={'prompt','negative','width','height','steps','seed','frames','fps'}:raise ValueError('Invalid video request')
    request({k:v for k,v in d.items() if k not in ('frames','fps')},video=True)
    if type(d['frames']) is not int or d['frames'] not in (5,9,17,33) or type(d['fps']) is not int or not 1<=d['fps']<=30:raise ValueError('Invalid video frame count or fps')
    return d

def video_check(p,w,h,fps,count):
    # The existing native writer emits exactly one DIB stream and idx1.
    stride=(w*3+3)&~3;size=stride*h
    if p.is_symlink() or not p.is_file() or p.stat().st_size>64*1024**2:raise ValueError('Invalid video output')
    with p.open('rb') as f:
        h0=f.read(224)
        u=lambda i:struct.unpack_from('<I',h0,i)[0]
        if len(h0)!=224 or h0[:4]!=b'RIFF' or h0[8:12]!=b'AVI ' or u(4)+8!=p.stat().st_size or h0[108:116]!=b'vidsDIB ' or u(48)!=count or u(64)!=w or u(68)!=h or u(128)!=1 or u(132)!=fps or h0[220:224]!=b'movi':raise ValueError('Invalid native AVI header')
        for _ in range(count):
            head=f.read(8)
            if len(head)!=8 or head[:4]!=b'00db' or struct.unpack_from('<I',head,4)[0]!=size:raise ValueError('Invalid native AVI frame')
            f.seek(size,1)
        head=f.read(8)
        if head!=b'idx1'+struct.pack('<I',count*16) or len(f.read(count*16))!=count*16 or f.read(1):raise ValueError('Invalid native AVI index')

def generate(lib,model,d,out,stop,backend='cpu',video=False,device=None,device_uuid=None,vulkan_uuid=None,metal_boot_id=None):
    d=video_request(d) if video else request(d);check(stop)
    if out.exists() or out.is_symlink():raise ValueError('Diffusion output already exists')
    memory_guard(model.stat().st_size,None)
    if metal_boot_id is not None:
        if backend!='metal' or video or any(x is not None for x in (device,device_uuid,vulkan_uuid)):raise ValueError('Metal identity requires a Metal still-image job')
        device=resolve_metal549(lib,metal_boot_id)
    if vulkan_uuid is not None:
        if backend!='vulkan' or video or device is not None or device_uuid is not None:raise ValueError('Vulkan UUID requires a Vulkan still-image job')
        device=resolve_vulkan548(lib,vulkan_uuid)
    if device_uuid is not None:
        if backend!='cuda' or device is not None or video:raise ValueError('CUDA UUID requires a CUDA still-image job')
        device,sample=cuda_device_by_uuid(device_uuid)
    else:sample=cuda_sample(device) if backend=='cuda' else None
    if backend=='cuda':check_cuda_arch(lib,cuda_guard(model.stat().st_size,sample))
    native=load(lib,backend);selected=select_backend(native,backend,device)
    print('Step backend '+selected.decode('ascii'),flush=True)
    progress=ctypes.CFUNCTYPE(None,ctypes.c_int,ctypes.c_int)
    native.avs_diffusion_e11_reset.argtypes=[];native.avs_diffusion_e11_reset.restype=None
    native.avs_diffusion_e11_cancel.argtypes=[];native.avs_diffusion_e11_cancel.restype=None
    graph='model' in d;fn=native.avs_diffusion_graph_run if graph else native.avs_diffusion_e11_run;fn.argtypes=[ctypes.c_char_p]*6+[ctypes.c_int]*3+[ctypes.c_int64]+[ctypes.c_int]*3+[ctypes.c_char_p]*2+[progress,ctypes.c_char_p,ctypes.c_int];fn.restype=ctypes.c_int
    if graph:fn.argtypes += [ctypes.c_float,ctypes.c_int,ctypes.c_int]
    @progress
    def cb(a,b):
        if a>=0 and b>0:print('Step '+str(a)+'/'+str(b),flush=True)
    done=threading.Event()
    def watch():
        while not done.wait(.1):
            if stop.is_set():native.avs_diffusion_e11_cancel();return
    native.avs_diffusion_e11_reset();check(stop);thread=threading.Thread(target=watch,daemon=True);thread.start()
    error=ctypes.create_string_buffer(4096)
    try:
        rc=fn(os.fsencode(model),b'',b'',b'',d['prompt'].encode(),d['negative'].encode(),d['width'],d['height'],d['steps'],d['seed'],d.get('frames',1),d.get('fps',1),min(8,os.cpu_count() or 1),selected,os.fsencode(out),cb,error,len(error),*([d['cfg'],int(d['sampler']=='euler_a'),int(d['scheduler']=='karras')] if graph else []))
        check(stop)
        if rc!=(d['frames'] if video else 1):raise RuntimeError('Native diffusion failed or unexpected frame count: '+error.value.decode('utf8','replace'))
        if video:video_check(out,d['width'],d['height'],d['fps'],rc)
        else:png_check(out,d['width'],d['height'])
        if device_uuid is not None and cuda_device_by_uuid(device_uuid)[0]!=device:raise ValueError('CUDA device mapping changed during generation')
        if vulkan_uuid is not None and resolve_vulkan548(lib,vulkan_uuid)!=device:raise ValueError('Vulkan device mapping changed during generation')
        if metal_boot_id is not None and resolve_metal549(lib,metal_boot_id)!=device:raise ValueError('Metal device mapping changed during generation')
        check(stop)
    except BaseException:
        out.unlink(missing_ok=True)
        raise
    finally:done.set();thread.join()
    return selected.decode("ascii")

def main(root,rid,models,job,mode,stop,backend='cpu'):
    if mode in ('runtime','repair'):install(root,rid,stop,backend,repair=mode=='repair');return
    if backend=='cuda':recover_cuda_repair(root)
    lib=runtime(root,rid,backend);video=mode in ('import-video','generate-video');record=root/('video-model.json' if video else 'model.json')
    if mode in ('setup','import-local','import-video'):
        options=read_json(job/'setup.json') if (job/'setup.json').exists() else {}
        if not isinstance(options,dict) or set(options)-{'model'}:raise ValueError('Invalid setup options')
        alias=options.get('model')
        if alias is not None and alias not in {f for _,f in CANDIDATES}:raise ValueError('Unsupported graph checkpoint alias')
        previous=validate(read_json(record)) if record.exists() else None
        m=validate(read_json(job/'local-model.json')) if mode in ('import-local','import-video') else previous if previous is not None and (alias is None or previous['file']==alias) else discover(stop,alias) if alias is not None else discover(stop)
        if mode in ('import-local','import-video') and m.get('source')!='local':raise ValueError('Local checkpoint only')
        if alias is not None and m['file']!=alias:raise ValueError('Graph checkpoint mismatch')
        memory_guard(m['size'],None)
        if backend=='cuda':check_cuda_arch(lib,cuda_guard(m['size'],cuda_sample()))
        model=verify_model(models,m) if m.get('source')=='local' else acquire(models,m,stop)
        # Only publish after actual image generation, not just a successful load.
        probe=dict(prompt='a red square on a white background',negative='',width=256,height=256,steps=1,seed=42)
        if m.get('source')!='local':probe.update(model=m['file'],cfg=7.0,sampler='euler',scheduler='discrete')
        if video:probe.update(frames=5,fps=8)
        generate(lib,model,probe,job/('probe.avi' if video else 'probe.png'),stop,backend,video=video)
        verify_model(models,m)
        check(stop)
        # job directory may be a different filesystem; stage beside record.
        with tempfile.NamedTemporaryFile(mode='w',dir=root,prefix='.model-',delete=False,encoding='utf8') as f:tmp=pathlib.Path(f.name);json.dump(m,f)
        try:tmp.replace(record)
        finally:tmp.unlink(missing_ok=True)
    elif mode in ('generate','generate-video'):
        m=validate(read_json(record));raw=read_json(job/'request.json');identity=None;vulkan_uuid=None;metal_boot_id=None
        if isinstance(raw,dict) and 'metal_boot_id549' in raw:
            if video or backend!='metal' or any(k in raw for k in ('graphics_device546','vulkan_uuid548','cuda_uuid545')):raise ValueError('Invalid Metal identity request')
            metal_boot_id=raw.pop('metal_boot_id549')
            if not valid_metal_identity549(metal_boot_id):raise ValueError('Invalid Metal identity request')
        if isinstance(raw,dict) and 'vulkan_uuid548' in raw:
            if video or backend!='vulkan' or 'graphics_device546' in raw or 'cuda_uuid545' in raw:raise ValueError('Invalid Vulkan UUID request')
            vulkan_uuid=raw.pop('vulkan_uuid548')
            if not isinstance(vulkan_uuid,str):raise ValueError('Invalid Vulkan UUID request')
        if isinstance(raw,dict) and 'cuda_uuid545' in raw:
            if video or backend!='cuda' or not isinstance(raw['cuda_uuid545'],str):raise ValueError('Invalid CUDA UUID request')
            identity=raw.pop('cuda_uuid545')
        device=None
        if isinstance(raw,dict) and 'graphics_device546' in raw:
            if identity is not None or video or backend not in ('vulkan','metal'):raise ValueError('Invalid graphics device request')
            device=raw.pop('graphics_device546')
            if not isinstance(device,str) or not any(row['name'].lower()==device.lower() for row in graphics_inventory546(lib,backend)):raise ValueError('GPU device no longer available')
        d=(video_request if video else request)(raw)
        if 'model' in d and d['model']!=m['file']:raise ValueError('Graph checkpoint mismatch; install exact alias in settings')
        model=verify_model(models,m);generate(lib,model,d,job/('video.avi' if video else 'image.png'),stop,backend,video=video,**({'metal_boot_id':metal_boot_id} if metal_boot_id is not None else {'vulkan_uuid':vulkan_uuid} if vulkan_uuid is not None else {'device_uuid':identity} if identity is not None else {'device':device} if device is not None else {}))
    else:raise ValueError('Invalid mode')

if __name__=='__main__':
    if sys.argv[1:]==['--cuda-inventory545']:
        print(json.dumps(cuda_inventory(detailed=True),separators=(',',':')));sys.exit(0)
    if len(sys.argv)==5 and sys.argv[1]=='--graphics-inventory546':
        root,rid,backend=pathlib.Path(sys.argv[2]),sys.argv[3],sys.argv[4]
        print(json.dumps(graphics_inventory548(runtime(root,rid,backend),backend),separators=(',',':')));sys.exit(0)
    if len(sys.argv)==4 and sys.argv[1]=='--probe':
        lib,backend=pathlib.Path(sys.argv[2]),sys.argv[3]
        if backend in ('metal','vulkan'):graphics_inventory548(lib,backend)
        else:load(lib,backend)
        sys.exit(0)
    stop=threading.Event();threading.Thread(target=lambda:(os.read(0,1),stop.set()),daemon=True).start()
    main(pathlib.Path(sys.argv[1]),sys.argv[2],pathlib.Path(sys.argv[3]),pathlib.Path(sys.argv[4]),sys.argv[5],stop,sys.argv[6] if len(sys.argv)>6 else 'cpu')
