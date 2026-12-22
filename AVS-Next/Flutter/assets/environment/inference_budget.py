"""Foundation StudioAiDeviceR100 / StudioInferenceMemoryR123a worker preflight.
Actual model size and a fresh host-memory estimate; not VRAM or a guarantee.
Run inside the private desktop worker before model initialization.
"""
import ctypes, pathlib, re, subprocess, sys, os, hashlib, json
MIB=1024**2
GIB=1024*MIB
EDITING_HOST=512*MIB
MAX_BYTES=1024**5

class MemoryStatus(ctypes.Structure):
    _fields_=[('length',ctypes.c_uint32),('load',ctypes.c_uint32),('total',ctypes.c_uint64),('available',ctypes.c_uint64),('page_total',ctypes.c_uint64),('page_available',ctypes.c_uint64),('virtual_total',ctypes.c_uint64),('virtual_available',ctypes.c_uint64),('extended',ctypes.c_uint64)]

def windows_available(query):
    m=MemoryStatus();m.length=ctypes.sizeof(m)
    if not query(ctypes.byref(m)) or not 0<=m.available<=m.total<=MAX_BYTES:raise RuntimeError('Windows available RAM probe failed')
    return m.available

def linux_available(text,limit=None,used=None):
    match=re.search(r'^MemAvailable:\s+(\d+) kB$',text,re.M)
    if not match:raise RuntimeError('Available RAM could not be measured')
    amount=int(match[1])*1024
    if not 0<=amount<=MAX_BYTES:raise RuntimeError('Invalid RAM sample')
    if limit is not None and limit.strip()!='max':
        cap,current=int(limit),int(used)
        if not 0<=cap<=MAX_BYTES or current<0:raise RuntimeError('Invalid cgroup limit')
        amount=min(amount,max(0,cap-current))
    return amount

def mac_available(text):
    size=re.search(r'page size of (\d+) bytes',text);free=re.search(r'^Pages free:\s+(\d+)\.$',text,re.M);inactive=re.search(r'^Pages inactive:\s+(\d+)\.$',text,re.M)
    if not size or not free or not inactive:raise RuntimeError('Available RAM could not be estimated')
    page=int(size[1]);amount=page*(int(free[1])+int(inactive[1]))
    if not 4096<=page<=65536 or not 0<=amount<=MAX_BYTES:raise RuntimeError('Invalid RAM sample')
    return amount

def available_memory():
    if sys.platform.startswith('linux'):
        cap=pathlib.Path('/sys/fs/cgroup/memory.max');used=pathlib.Path('/sys/fs/cgroup/memory.current')
        return linux_available(pathlib.Path('/proc/meminfo').read_text(),cap.read_text() if cap.is_file() and used.is_file() else None,used.read_text() if cap.is_file() and used.is_file() else None)
    if sys.platform=='darwin':return mac_available(subprocess.check_output(['/usr/bin/vm_stat'],text=True,timeout=10))
    if sys.platform=='win32':
        query=ctypes.WinDLL('kernel32',use_last_error=True).GlobalMemoryStatusEx
        query.argtypes=[ctypes.POINTER(MemoryStatus)];query.restype=ctypes.c_int
        return windows_available(query)
    raise RuntimeError('Unsupported RAM probe')

def peak(work,model_bytes):
    if type(model_bytes) is not int or not 0<model_bytes:raise ValueError('Invalid model size')
    factors={'llm':(2,1),'image':(2,3),'whisper':(3,1),'speech':(3,1),'bert':(3,1)}
    factor,extra=factors[work];return factor*model_bytes+extra*GIB

def guard(work,model_bytes,available):
    guard_need(work,peak(work,model_bytes),available)

def guard_need(work,need,available):
    if type(need) is not int or not 0<need<=MAX_BYTES:raise ValueError('Invalid RAM estimate')
    if type(available) is not int or not 0<=available<=MAX_BYTES:raise RuntimeError('Unverified RAM estimate')
    remaining=available-max(256*MIB,(available+9)//10)-EDITING_HOST
    if remaining<need:raise RuntimeError('Insufficient estimated available RAM including editing reserve: '+work)

# For legacy speech engines whose catalogue can load several models at startup.
# The minimum is an admission estimate, not a measurement of model allocation.
SPEECH_WEIGHT_SUFFIXES={'.aivmx','.onnx','.safetensors','.pt','.pth','.vvm'}
def speech_payload_bytes(roots,suffixes=SPEECH_WEIGHT_SUFFIXES,minimum=1):
    if type(minimum) is not int or minimum<1:raise ValueError('Speech model minimum invalid')
    def fail(error):raise error
    seen=set();total=0;entries=0
    for raw in roots:
        root=pathlib.Path(raw)
        if not root.exists():continue
        if root.is_symlink() or not root.is_dir():raise ValueError('Invalid speech model root')
        boundary=root.resolve()
        for current,dirs,files in os.walk(root,followlinks=False,onerror=fail):
            entries+=len(dirs)+len(files)
            if entries>100000:raise ValueError('Speech model inventory limit')
            # Do not traverse symlink directories. File links are permitted only
            # to regular model files within the same root (e.g. local HF cache).
            for name in files:
                p=pathlib.Path(current)/name
                if p.suffix.lower() not in suffixes:continue
                resolved=p.resolve(strict=True)
                if not resolved.is_relative_to(boundary) or not resolved.is_file():raise ValueError('Unsafe speech model path')
                if resolved in seen:continue
                seen.add(resolved);size=resolved.stat().st_size
                if size<=0:raise ValueError('Speech model size limit')
                total+=size
    return max(total,minimum)
def guard_voicevox(target):
    p=pathlib.Path(target)/'voicevox/0.vvm'
    if p.is_symlink() or not p.is_file():raise ValueError('Missing verified VOICEVOX model')
    advisory('speech',p.stat().st_size)
def guard_aivis(engine,home):
    # An initial default model may be fetched by the owned engine after start.
    # Reserve at least 512 MiB of model payload even if none is on disk yet.
    advisory('speech',speech_payload_bytes((engine,home),minimum=512*MIB))
def guard_teto(target,bundle):
    p=pathlib.Path(target)/'voicevox/0.vvm'
    if p.is_symlink() or not p.is_file():raise ValueError('Missing verified VOICEVOX model')
    bank=speech_payload_bytes((pathlib.Path(bundle)/'voicebanks',),suffixes={'.wav','.frq','.pmk'},minimum=128*MIB)
    advisory('speech',p.stat().st_size+bank)

# Exact admission estimate from StudioOpenUtauAdmissionR141c1. Keep independent
# of the old worker's full file validation; both are required before execution.
def openutau_estimate(raw,expected,render):
    if not 0<len(raw)<=16*MIB or not re.fullmatch('[0-9a-fA-F]{64}',expected) or hashlib.sha256(raw).hexdigest()!=expected.lower():raise ValueError('OpenUtau manifest SHA-256 mismatch')
    def pairs(items):
        result={}
        for k,v in items:
            if k in result:raise ValueError('Duplicate OpenUtau manifest key')
            result[k]=v
        return result
    obj=json.loads(raw,object_pairs_hook=pairs);files=obj['files']
    if type(obj['schema']) is not int or obj['schema']!=1 or obj['engine']!='OpenUtau 0.1.565' or not isinstance(files,dict) or not 0<len(files)<=20000:raise ValueError('OpenUtau manifest format')
    names=set();total=banks=0
    for name,row in files.items():
        size=row['bytes']
        if name.lower() in names or not name.startswith(('host/','voicebanks/')) or type(size) is not int or not 0<=size<=8*GIB-total:raise ValueError('OpenUtau manifest entry or size')
        names.add(name.lower());total+=size
        if name.startswith('voicebanks/'):banks+=size
    return 2*banks+(3072 if render else 1024)*MIB

def guard_openutau(root,expected,render):
    p=pathlib.Path(root)/'manifest.json'
    if p.is_symlink() or not p.is_file() or p.stat().st_size>16*MIB:raise ValueError('Invalid OpenUtau manifest')
    advisory_need('OpenUtau',openutau_estimate(p.read_bytes(),expected,render))

# Model sizing is advisory; actual loader/OS allocation remains authoritative.
def advisory_need(work,need):
    try:guard_need(work,need,available_memory())
    except (RuntimeError,ValueError,OSError,OverflowError,subprocess.SubprocessError) as e:print('Memory estimate (advisory): '+str(e),flush=True)
def advisory(work,model_bytes):
    advisory_need(work,peak(work,model_bytes))
