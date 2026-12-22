"""Desktop private PyTorch (Windows x64, Linux x64/ARM64, macOS ARM64; explicit MPS on Apple Silicon). Foundation's actual tensor probe/IMAGE
contract and locked metadata validator are reused unchanged. This is a new
fixed dependency bundle, not a claim that Foundation installed PyTorch.
No pip, sdist build, .pth startup code or external server. Windows CUDA profile is separately approved.
Approved native packages run with the application's privileges, NOT sandboxed.
"""
import contextlib, hashlib, importlib, json, os, platform, re, shutil, stat, sys, tempfile, time, urllib.parse as url, urllib.request as net, urllib.error as net_error, zipfile
from email.parser import BytesParser
from html.parser import HTMLParser
from pathlib import Path
from _avs_packaging_e11c.tags import sys_tags, parse_tag
from _avs_packaging_e11c.utils import parse_wheel_filename, canonicalize_name
from _avs_packaging_e11c.specifiers import SpecifierSet
from avs_dependencies_e11c import validate, torch_tensor_probe
from native_numpy import tensor_graph,selected_tensor_trial,high_resolution_tensor_trial,standard_tensor_plan,BoundedImageTensor,TENSOR_EDGE
from avs_graph_e11c4c import selected_pixel_plan

# New pin chosen from the real CPU test environment, not an Avalonia pin.
PINS={'torch':'2.10.0+cpu','filelock':'3.29.0','typing-extensions':'4.16.0','setuptools':'82.0.1','sympy':'1.14.0','networkx':'3.6.1','jinja2':'3.1.6','fsspec':'2026.4.0','markupsafe':'3.0.3','mpmath':'1.3.0'}
ROOTS={'torch':{'torch','torchgen','functorch'},'filelock':{'filelock'},'typing-extensions':{'typing_extensions.py'},'setuptools':{'setuptools','_distutils_hack'},'sympy':{'sympy','isympy.py'},'networkx':{'networkx'},'jinja2':{'jinja2'},'fsspec':{'fsspec'},'markupsafe':{'markupsafe'},'mpmath':{'mpmath'}}
INDEX='https://download.pytorch.org/whl/cpu/torch/'
MAX_WHEEL=1024**3; MAX_EXPANDED=3*1024**3; MAX_FILES=35000
HOSTS={'download.pytorch.org','download-r2.pytorch.org'}
PROFILE527='default'
# Linux CUDA wheel closure: pinned independently from Windows. Actual wheel
# metadata must still satisfy validate() before executing any package.
CUDA_LINUX528={'nvidia-cublas-cu12':'12.8.4.1','nvidia-cuda-cupti-cu12':'12.8.90','nvidia-cuda-nvrtc-cu12':'12.8.93','nvidia-cuda-runtime-cu12':'12.8.90','nvidia-cudnn-cu12':'9.10.2.21','nvidia-cufft-cu12':'11.3.3.83','nvidia-cufile-cu12':'1.13.1.3','nvidia-curand-cu12':'10.3.9.90','nvidia-cusolver-cu12':'11.7.3.90','nvidia-cusparse-cu12':'12.5.8.93','nvidia-cusparselt-cu12':'0.7.1','nvidia-nccl-cu12':'2.27.5','nvidia-nvjitlink-cu12':'12.8.93','nvidia-nvshmem-cu12':'3.4.5','nvidia-nvtx-cu12':'12.8.90','triton':'3.6.0','cuda-bindings':'12.9.4','cuda-pathfinder':'1.3.4'}
BASE_PINS528=dict(PINS);BASE_ROOTS528=dict(ROOTS)
def package_limit528(name):return MAX_WHEEL if name=='torch' or name in CUDA_LINUX528 else 128*1024**2


def configure527(profile):
    global PROFILE527,INDEX,MAX_WHEEL,MAX_EXPANDED
    if profile not in ('default','cu128'):raise ValueError('unsupported PyTorch profile')
    if profile=='cu128' and not abi().startswith(('win-x64-','linux-x64-')):raise ValueError('CUDA wheel profile requires Windows/Linux x64')
    PINS.clear();PINS.update(BASE_PINS528);ROOTS.clear();ROOTS.update(BASE_ROOTS528)
    if profile=='cu128' and sys.platform=='linux':
        PINS.update(CUDA_LINUX528);ROOTS.update({n:{'triton','triton_kernels'} if n=='triton' else {'cuda'} if n.startswith('cuda-') else {'nvidia'} for n in CUDA_LINUX528})
    PROFILE527=profile
    INDEX='https://download.pytorch.org/whl/'+('cu128' if profile=='cu128' else 'cpu')+'/torch/'
    MAX_WHEEL=(5 if profile=='cu128' else 1)*1024**3
    MAX_EXPANDED=(24 if profile=='cu128' and sys.platform=='linux' else 12 if profile=='cu128' else 3)*1024**3

def torch_path527(base):return base/('native-torch-cu128-527' if PROFILE527=='cu128' else 'native-torch-v1')
def wheel_prefix527():return '/whl/'+('cu128' if PROFILE527=='cu128' else 'cpu')+'/'


def abi():
    machine=platform.machine().lower()
    rid={('linux','x86_64'):'linux-x64',('linux','aarch64'):'linux-arm64',('linux','arm64'):'linux-arm64',('win32','amd64'):'win-x64',('win32','x86_64'):'win-x64',('darwin','arm64'):'osx-arm64'}.get((sys.platform,machine))
    if not rid or sys.implementation.name!='cpython' or sys.version_info[:2] not in ((3,11),(3,12),(3,13)):raise ValueError('Unsupported PyTorch desktop ABI (CPython 3.11–3.13 required)')
    return rid+'-cp%d%d'%sys.version_info[:2]

def pin(name):
    return '2.10.0+cu128' if name=='torch' and PROFILE527=='cu128' else '2.10.0' if name=='torch' and sys.platform=='darwin' else PINS[name]

def safe_component(part):
    # Windows normalization aliases (also rejected on Unix for portable locks).
    return bool(part) and part not in ('.','..') and not part.endswith((' ','.')) and not re.search(r'[\\:\x00-\x1f<>"|?*]',part) and not re.fullmatch(r'(?i:CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])',part.split('.')[0].rstrip(' '))

def native_entry(name):
    if sys.platform=='win32':return name.lower().endswith(('.dll','.pyd'))
    if sys.platform=='darwin':return name.lower().endswith(('.dylib','.so'))
    return re.search(r'\.so(?:\.[0-9]+)*$',name) is not None

def descriptor(d):
    if not isinstance(d,dict) or set(d)!={'name','version','filename','sha256','url'} or d['name'] not in PINS or d['version']!=pin(d['name']) or not re.fullmatch(r'[a-f0-9]{64}',d['sha256']) or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',d['filename']):raise ValueError('invalid fixed PyTorch bundle descriptor')
    n,v,_,tags=parse_wheel_filename(d['filename'])
    if n!=d['name'] or str(v)!=d['version'] or not tags.intersection(sys_tags()):raise ValueError('wheel ABI/identity mismatch')
    u=url.urlsplit(d['url']);hosts=HOSTS if n=='torch' else {'files.pythonhosted.org'}
    if u.scheme!='https' or u.netloc not in hosts or u.query or u.fragment or url.unquote(u.path.rsplit('/',1)[-1])!=d['filename'] or not u.path.startswith(wheel_prefix527() if n=='torch' else '/packages/'):raise ValueError('unapproved wheel URL')
    return d

def lock_check(lock):
    if not isinstance(lock,dict) or set(lock)!={'schema','abi','packages'} or lock['schema']!=1 or lock['abi']!=abi() or not isinstance(lock['packages'],list) or len(lock['packages'])!=len(PINS):raise ValueError('invalid CPU PyTorch bundle lock')
    entries={}
    for d in lock['packages']:
        descriptor(d)
        if d['name'] in entries:raise ValueError('duplicate bundle dependency')
        entries[d['name']]=d
    if set(entries)!=set(PINS):raise ValueError('missing fixed bundle dependency')
    return entries

class Links(HTMLParser):
    def __init__(self):super().__init__();self.links=[]
    def handle_starttag(self,tag,attrs):
        a=dict(attrs)
        if tag=='a' and 'href' in a and 'data-yanked' not in a:self.links.append(a)

class Redirect(net.HTTPRedirectHandler):
    def __init__(self,filename=None):self.filename=filename
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        u=url.urlsplit(newurl)
        if self.filename is None or u.scheme!='https' or u.netloc not in HOSTS or not u.path.startswith(wheel_prefix527()) or url.unquote(u.path.rsplit('/',1)[-1])!=self.filename or u.query or u.fragment:raise ValueError('unapproved PyTorch redirect')
        return super().redirect_request(req,fp,code,msg,headers,newurl)

def response(address,filename=None,offset=0):
    import ssl
    return net.build_opener(net.ProxyHandler({}),Redirect(filename),net.HTTPSHandler(context=ssl.create_default_context())).open(net.Request(address,headers={'User-Agent':'AVS-Next','Accept-Encoding':'identity',**({'Range':f'bytes={offset}-'} if offset else {})}),timeout=30)

def index_bytes():
    with response(INDEX) as r:
        b=r.read(8*1024**2+1)
        if r.status!=200 or len(b)>8*1024**2:raise ValueError('PyTorch index response limit')
        return b

def select_torch(raw):
    parser=Links();parser.feed(raw.decode('utf-8'));ranks={t:i for i,t in enumerate(sys_tags())};matches=[]
    for a in parser.links:
        try:
            address=url.urljoin(INDEX,a['href']);u=url.urlsplit(address);h=u.fragment
            if not re.fullmatch(r'sha256=[a-fA-F0-9]{64}',h):continue
            f=url.unquote(u.path.rsplit('/',1)[-1]);d=descriptor(dict(name='torch',version=pin('torch'),filename=f,sha256=h[7:].lower(),url=url.urldefrag(address)[0]))
            if a.get('data-requires-python') and not SpecifierSet(a['data-requires-python']).contains(platform.python_version()):continue
            tags=parse_wheel_filename(f)[3];matches.append((min(ranks[t] for t in tags if t in ranks),f,d))
        except (ValueError,KeyError,TypeError):continue
    if not matches:raise ValueError('No hashed official PyTorch wheel for selected profile and ABI')
    matches.sort(key=lambda x:x[:2]);return matches[0][2]

def select_dependency(name,raw):
    if canonicalize_name(raw['info']['name'])!=name or raw['info']['version']!=PINS[name]:raise ValueError('PyPI fixed identity mismatch')
    ranks={t:i for i,t in enumerate(sys_tags())};matches=[]
    for f in raw['urls']:
        try:
            if f.get('packagetype')!='bdist_wheel' or f.get('yanked') is not False or type(f['size']) is not int or not 0<f['size']<=package_limit528(name):continue
            d=descriptor(dict(name=name,version=PINS[name],filename=f['filename'],sha256=f['digests']['sha256'],url=f['url']))
            if f.get('requires_python') and not SpecifierSet(f['requires_python']).contains(platform.python_version()):continue
            tags=parse_wheel_filename(d['filename'])[3];matches.append((min(ranks[t] for t in tags if t in ranks),d['filename'],d))
        except (KeyError,TypeError,ValueError):continue
    if not matches:raise ValueError('No compatible fixed dependency wheel: '+name)
    matches.sort(key=lambda x:x[:2]);return matches[0][2]

def plan(release):
    lock={'schema':1,'abi':abi(),'packages':[select_torch(index_bytes())]+[select_dependency(n,release(n,v)) for n,v in PINS.items() if n!='torch']}
    lock_check(lock);return lock

def digest(p):
    h=hashlib.sha256()
    with p.open('rb') as f:
        for chunk in iter(lambda:f.read(1024**2),b''):h.update(chunk)
    return h.hexdigest()

def acquire(d,cache):
    # Foundation StudioAutoSetupR141ifix6.Fetch: retain only a hash-keyed
    # partial, check range/length, restart on HTTP 200, publish after SHA256.
    # The PyTorch simple index supplies a hash but not necessarily a size.
    descriptor(d);p=cache/(d['sha256']+'.whl');limit=package_limit528(d['name'])
    if p.is_symlink() or p.exists() and not p.is_file():raise ValueError('invalid wheel cache')
    if p.is_file() and 0<p.stat().st_size<=limit and digest(p)==d['sha256']:return p
    part=p.with_suffix('.whl.part')
    if part.is_symlink() or part.exists() and not part.is_file():raise ValueError('invalid partial wheel')
    offset=part.stat().st_size if part.exists() else 0
    if offset>limit:part.unlink();offset=0
    if offset and digest(part)==d['sha256']:os.replace(part,p);return p
    filename=d['filename'] if d['name']=='torch' else None
    deadline=time.monotonic()+1200
    try:r=response(d['url'],filename,offset) if offset else response(d['url'],filename)
    except net_error.HTTPError as e:
        if e.code==416 and offset:part.unlink(missing_ok=True)
        raise
    with r:
        declared=r.headers.get('Content-Length');expected=None
        if r.status==206:
            range_header=re.fullmatch(r'bytes (\d+)-(\d+)/(\d+)',r.headers.get('Content-Range',''))
            if not offset or not range_header or int(range_header[1])!=offset or int(range_header[2])+1!=int(range_header[3]) or not offset<int(range_header[3])<=limit:
                part.unlink(missing_ok=True);raise ValueError('wheel resume range mismatch')
            expected=int(range_header[3])-offset
            if declared is not None and int(declared)!=expected:part.unlink(missing_ok=True);raise ValueError('wheel resume length mismatch')
        elif r.status==200:
            offset=0
            if declared is not None:expected=int(declared)
        else:raise ValueError('wheel HTTP failure')
        if expected is not None and not 0<expected<=limit-offset:raise ValueError('wheel size limit')
        if r.headers.get('Content-Encoding','identity').lower()!='identity':raise ValueError('unexpected encoded wheel response')
        size=0
        with part.open('ab' if offset else 'wb') as out:
            while True:
                if time.monotonic()>deadline:raise TimeoutError('wheel download timeout')
                b=r.read(1024**2)
                if not b:break
                size+=len(b)
                if offset+size>limit or expected is not None and size>expected:
                    out.close();part.unlink(missing_ok=True);raise ValueError('wheel size limit')
                out.write(b)
            out.flush();os.fsync(out.fileno())
        if not size or expected is not None and size!=expected:raise IOError('Incomplete wheel; retry to resume')
    if digest(part)!=d['sha256']:part.unlink(missing_ok=True);raise ValueError('wheel hash mismatch')
    os.replace(part,p);return p

def expand(d,p,site,seen,budget):
    descriptor(d)
    if p.is_symlink() or not p.is_file() or not 0<p.stat().st_size<=MAX_WHEEL or digest(p)!=d['sha256']:raise ValueError('wheel cache SHA256 mismatch')
    n,v,_,tags=parse_wheel_filename(d['filename']);meta=d['filename'].split('-')[0]+'-'+d['filename'].split('-')[1]+'.dist-info'
    with zipfile.ZipFile(p) as z:
        rows=z.infolist();local=set();files=set();native=False
        if not 0<len(rows)<=MAX_FILES:raise ValueError('wheel file count limit')
        for f in rows:
            parts=f.filename.rstrip('/').split('/');key='/'.join(parts).casefold();mode=stat.S_IFMT(f.external_attr>>16)
            if len(f.filename)>512 or any(not safe_component(a) for a in parts) or key in local or mode not in (0,stat.S_IFREG,stat.S_IFDIR) or (mode==stat.S_IFDIR and not f.is_dir()):raise ValueError('unsafe native wheel entry')
            local.add(key);budget[0]+=f.file_size;budget[1]+=1
            if budget[0]>MAX_EXPANDED or budget[1]>MAX_FILES or f.file_size>MAX_WHEEL:raise ValueError('bundle expanded size limit')
            # Wheel script entrypoints are not installed or run. Never enable .pth.
            if parts[0].endswith('.data') and parts[0]==meta.removesuffix('.dist-info')+'.data' and len(parts)>1 and parts[1]=='scripts':continue
            if n=='torch' and sys.platform=='win32' and parts[0]=='torch' and len(parts)==3 and parts[1]=='bin' and parts[2].lower().endswith('.exe'):continue # unused command-line entrypoints
            if n=='setuptools' and (f.filename=='distutils-precedence.pth' or re.fullmatch(r'setuptools/(?:cli|gui)(?:-32|-64|-arm64)?\.exe',f.filename)):continue # unused Windows launchers; never run .pth
            if parts[0] not in ROOTS[n]|{meta} or f.filename.lower().endswith(('.pth','.exe','.bat','.cmd','.ps1','.pyc','.pyo')):raise ValueError('unexpected bundle wheel content: '+f.filename)
            if not f.is_dir():
                if key in seen:
                    # NVIDIA packages share a namespace initializer. Only byte-
                    # identical copies of this one file can be co-installed.
                    if ((n.startswith('nvidia-') and f.filename=='nvidia/__init__.py') or (n.startswith('cuda-') and f.filename=='cuda/__init__.py')) and f.file_size<=65536 and (site/f.filename).read_bytes()==z.read(f):continue
                    raise ValueError('bundle file collision')
                files.add(f.filename);seen.add(key)
            if not f.is_dir() and native_entry(f.filename):native=True
        if not {meta+'/METADATA',meta+'/WHEEL',meta+'/RECORD'}<=files or (n=='torch' and not native):raise ValueError('wheel metadata/native payload incomplete')
        for k in ('METADATA','WHEEL'):
            if z.getinfo(meta+'/'+k).file_size>2*1024**2:raise ValueError('wheel metadata limit')
        m=BytesParser().parsebytes(z.read(meta+'/METADATA'));w=BytesParser().parsebytes(z.read(meta+'/WHEEL'))
        if canonicalize_name(m.get('Name',''))!=n or m.get('Version')!=str(v) or set().union(*(parse_tag(t) for t in w.get_all('Tag',[])))!=tags:raise ValueError('wheel metadata/tag mismatch')
        for f in rows:
            if f.filename not in files:continue
            dest=site.joinpath(*f.filename.split('/'));dest.parent.mkdir(parents=True,exist_ok=True)
            with z.open(f) as src,dest.open('xb') as out:shutil.copyfileobj(src,out,1024**2)
            # Triton CUDA compiler helpers are native executable files, not
            # arbitrary wheel scripts. Preserve only their needed execute bit.
            if n=='triton' and sys.platform=='linux' and re.fullmatch(r'triton/backends/nvidia/bin/(?:ptxas(?:-blackwell)?|cuobjdump|nvdisasm)',f.filename):dest.chmod(0o755)
    return {'requires_python':m.get('Requires-Python') or 'unspecified','requires_dist':m.get_all('Requires-Dist',[])}

def inventory(site):
    result={};total=0
    for p in site.rglob('*'):
        if p.is_symlink():raise ValueError('bundle symlink rejected')
        if p.is_dir():continue
        if not p.is_file():raise ValueError('invalid bundle entry')
        total+=p.stat().st_size
        if total>MAX_EXPANDED or len(result)>=MAX_FILES:raise ValueError('bundle inventory limit')
        result[p.relative_to(site).as_posix()]=digest(p)
    return result

def record_tree(root,target):
    p=target/'receipt.json';site=target/'site'
    if root.is_symlink() or target.is_symlink() or site.is_symlink() or p.is_symlink() or not p.is_file() or p.stat().st_size>12*1024**2:raise ValueError('CPU PyTorch not installed')
    rec=json.loads(p.read_bytes());lock_check(rec['lock'])
    if inventory(site)!=rec['files']:raise ValueError('CPU PyTorch environment modified')
    return rec['lock']

def record(root):
    if sys.platform=='win32':recover_activation(root)
    return record_tree(root,root/'installed')

# Foundation torch_tensor_probe and ImageTensorE11c4b remain the CPU reference.
# MPS is a separate, explicit device path for bounded IMAGE graphs.
from avs_dependencies_e11c import ImageTensorE11c4b

class DeviceImageTensor(BoundedImageTensor):
    # Keep the old explicit adapter's default 128 contract. The standard
    # graph runner opts into the bounded HD contract; approved mixed custom
    # jobs select their own 128/512 bound.
    def __init__(self,torch,device,dimension_limit=128):
        super().__init__(torch,'torch',device,dimension_limit)

def verify_device(torch,device):
    if device=='cpu':return
    if device!='mps' or sys.platform!='darwin' or platform.machine().lower()!='arm64':raise ValueError('MPS requires macOS Apple Silicon')
    if not torch.backends.mps.is_built() or not torch.backends.mps.is_available():raise ValueError('MPS backend unavailable; CPU fallback refused')

def device_trial(torch,device):
    # Same arithmetic and expected values as Foundation torch_tensor_probe.
    with torch.inference_mode():
        x=torch.arange(24,dtype=torch.float32,device=device).reshape(1,2,4,3)/23
        cropped=(1-x)[:,:,1:3,:]
        weights=torch.tensor([.25,.5,.25],dtype=torch.float32,device=device)
        gray=(cropped*weights).sum(dim=-1,keepdim=True)
        rgb=gray.expand(1,2,2,3).contiguous();nchw=rgb.permute(0,3,1,2).contiguous()
        if any(t.device.type!=device for t in (x,cropped,weights,gray,rgb,nchw)):raise ValueError('tensor device changed')
        if device=='mps':torch.mps.synchronize()
        cpu=rgb.to('cpu');expected=torch.tensor([[19/23,16/23],[7/23,4/23]],dtype=torch.float32)
        if tuple(cpu.shape)!=(1,2,2,3) or tuple(nchw.shape)!=(1,3,2,2) or not torch.isfinite(cpu).all().item() or not torch.allclose(cpu[0,:,:,0],expected,atol=1e-6,rtol=0) or not torch.equal(nchw.permute(0,2,3,1).to('cpu'),cpu):raise ValueError('device tensor trial failed')
        # Verify the actual IMAGE execution contract as well, including a
        # half-up blend and multiple PNG outputs against the original CPU path.
        def node(kind,**inputs):return dict(class_type=kind,inputs=inputs)
        graph={'a':node('EmptyImage',width=7,height=3,batch_size=1,color=0xff0000),'b':node('EmptyImage',width=7,height=3,batch_size=1,color=0x0000ff),'mix':node('AVSBlendSolidImages',a=['a',0],b=['b',0],weight=50),'invert':node('ImageInvert',image=['mix',0]),'saveA':node('SaveImage',images=['mix',0],filename_prefix='Blend'),'saveB':node('SaveImage',images=['invert',0],filename_prefix='Invert')}
        actual=tensor_graph(torch,graph,backend='torch',tensor=DeviceImageTensor(torch,device))
        expected=tensor_graph(torch,graph,backend='torch')
        if device=='mps':torch.mps.synchronize()
        if actual!=expected or len(actual['outputs'])!=2:raise ValueError('device IMAGE graph trial failed')
        return dict(backend='torch',version=str(torch.__version__),device=device,dtype='float32',passed=True,pytorch_verified=True,comfy_tensor_nodes_verified=True)

def execute(site,graph=None,custom=None,device='cpu',*,images=None,allow_mixed_custom_mps453=False,allow_audio_custom_mps474=False):
    # Only the verified custom dispatchers may opt a callback into MPS.
    allowed_custom=allow_mixed_custom_mps453 or allow_audio_custom_mps474
    if (allow_mixed_custom_mps453 and allow_audio_custom_mps474) or device not in ('cpu','mps') or (device!='cpu' and custom is not None and not allowed_custom) or (allowed_custom and (device!='mps' or custom is None or graph is not None or images is not None)) or (images is not None and (graph is None or custom is not None)):raise ValueError('unsupported PyTorch execution device or selected IMAGE request')
    if 'torch' in sys.modules:raise ValueError('PyTorch already imported')
    sys.path.insert(0,str(site));importlib.invalidate_caches()
    os.environ.update(OMP_NUM_THREADS='2',MKL_NUM_THREADS='2',OPENBLAS_NUM_THREADS='2',PYTORCH_ENABLE_MPS_FALLBACK='0')
    if PROFILE527!='cu128':os.environ['CUDA_VISIBLE_DEVICES']=''
    if sys.platform=='win32':
        # Keep handle alive while all native operations run. No inherited PATH.
        dll_dir=site/'torch'/'lib'
        if not dll_dir.is_dir() or dll_dir.is_symlink():raise ValueError('PyTorch DLL directory missing')
        dll_handle=os.add_dll_directory(str(dll_dir.resolve()))
    with contextlib.redirect_stdout(sys.stderr):
        torch=importlib.import_module('torch')
        if torch.__version__!=pin('torch') or not Path(torch.__file__).resolve().is_relative_to(site.resolve()) or (torch.version.cuda!='12.8' if PROFILE527=='cu128' else torch.version.cuda is not None):raise ValueError('PyTorch profile version/origin mismatch')
        if PROFILE527=='cu128':
            from comfy_gpu527 import gpu_probe527
            from importlib import machinery
            origin=getattr(torch._C,'__file__','')
            if not origin or not origin.endswith(tuple(machinery.EXTENSION_SUFFIXES)) or not Path(origin).resolve().is_relative_to(site.resolve()):raise ValueError('CUDA native extension origin mismatch')
            # CUDA visibility must remain available for the explicit GPU bundle probe.
            gpu_probe527(torch,'cuda')
        torch.set_num_threads(2);torch.set_num_interop_threads(1)
        verify_device(torch,device)
        reference=torch_tensor_probe(torch)
        result=dict(ok=True,executed=True,gpu_probe527=PROFILE527=='cu128',tensor=reference if device=='cpu' else device_trial(torch,device),tensor_device=device)
        with torch.inference_mode():
            adapter=DeviceImageTensor(torch,device,TENSOR_EDGE) if device=='mps' else None
            result['selected_image_probe']=selected_tensor_trial(torch,'torch',tensor=adapter) and high_resolution_tensor_trial(torch,'torch',tensor=adapter)
            if graph is not None:result.update(tensor_graph(torch,graph,backend='torch',tensor=adapter,images=images))
            if device=='mps':torch.mps.synchronize()
        if custom is not None:
            with torch.inference_mode():
                result.update(custom(torch))
                if device=='mps':
                    torch.mps.synchronize()
                    if allow_audio_custom_mps474:
                        if result.get('audio_device474')!='mps' or result.get('audio_requested_device474')!='mps' or result.get('audio_executed470') is not True:raise ValueError('Metal custom AUDIO execution receipt mismatch')
                    elif result.get('mixed_image_device450')!='mps' or result.get('mixed_image_executed450') is not True:raise ValueError('Metal custom IMAGE execution receipt mismatch')
    return result

def dispatch(req,root,release):
    abi();op=req['op']
    if root.is_symlink():raise ValueError('invalid torch root')
    if sys.platform=='win32':recover_activation(root)
    if op=='torch_status':return dict(ok=True,lock=record(root))
    if op=='torch_plan':
        try:return dict(ok=True,lock=record(root),cached=True)
        except (ValueError,OSError,KeyError):return dict(ok=True,lock=plan(release),cached=False)
    if op not in ('torch_install','torch_graph','torch_pixel_graph','torch_device_probe','torch_probe_pending','torch_commit_pending') or req.get('approved') is not True:raise ValueError('explicit native PyTorch approval required')
    lock=req['lock'];entries=lock_check(lock)
    if op in ('torch_probe_pending','torch_commit_pending'):
        if sys.platform!='win32':raise ValueError('Windows pending install only')
        return pending_operation(req,root,lock)
    if op in ('torch_graph','torch_pixel_graph','torch_device_probe'):
        device=req.get('device','cpu')
        if device not in ('cpu','mps') or device=='mps' and not abi().startswith('osx-arm64-'):raise ValueError('unsupported PyTorch device')
        if record(root)!=lock:raise ValueError('PyTorch receipt changed; approve again')
        if op=='torch_pixel_graph':
            if set(req)!={'op','workflow','images','lock','approved','device'} or not isinstance(req['images'],dict) or not req['images']:raise ValueError('unexpected selected IMAGE fields')
            standard_tensor_plan(req['workflow'],req['images'])
            return execute(root/'installed'/'site',req['workflow'],device=device,images=req['images'])
        if 'images' in req:raise ValueError('use torch_pixel_graph for selected images')
        if op=='torch_graph':standard_tensor_plan(req['workflow'])
        return execute(root/'installed'/'site',req['workflow'] if op=='torch_graph' else None,device=device)
    try:installed=record(root)
    except (ValueError,OSError,KeyError):installed=None
    if installed==lock:return dict(execute(root/'installed'/'site'),installed=True)
    root.mkdir(parents=True,exist_ok=True);cache=root/'downloads';cache.mkdir(exist_ok=True)
    if cache.is_symlink():raise ValueError('invalid torch cache')
    if plan(release)!=lock:raise ValueError('official bundle metadata changed; approve again')
    if shutil.disk_usage(root).free<(35 if PROFILE527=='cu128' and sys.platform=='linux' else 20 if PROFILE527=='cu128' else 5)*1024**3:raise ValueError('insufficient PyTorch installation storage')
    with tempfile.TemporaryDirectory(prefix='.torch-stage-',dir=root) as tmp:
        stage=Path(tmp)/'new';site=stage/'site';site.mkdir(parents=True);seen=set();budget=[0,0];metadata={}
        for n,d in entries.items():metadata[n]=expand(d,acquire(d,cache),site,seen,budget)
        validate(entries,metadata) # exact legacy PEP508 dependency closure
        files=inventory(site)
        (stage/'receipt.json').write_text(json.dumps(dict(lock=lock,files=files),sort_keys=True),encoding='utf-8')
        if sys.platform=='win32':
            # DLLs cannot be moved while the importing process is alive.
            import uuid
            token=uuid.uuid4().hex;pending=root/'pending286'
            (stage/'token').write_text(token,encoding='ascii')
            if pending.is_symlink():raise ValueError('invalid pending directory')
            if pending.exists():shutil.rmtree(pending)
            stage.rename(pending)
            return dict(ok=True,installed=False,pending=token)
        result=execute(site)
        if PROFILE527=='cu128' and result.get('gpu_probe527') is not True:raise ValueError('CUDA GPU verification failed')
        if inventory(site)!=files:raise ValueError('bundle changed during execution probe')
        target=root/'installed';backup=Path(tmp)/'previous'
        if target.is_symlink():raise ValueError('invalid prior torch directory')
        if target.exists():target.rename(backup)
        try:stage.rename(target)
        except BaseException:
            if backup.exists():backup.rename(target)
            raise
        return dict(result,installed=True)


def pending_operation(req,root,lock):
    pending=root/'pending286';token=req.get('pending');proof=pending/'probe.json';marker=pending/'token'
    if pending.is_symlink():raise ValueError('invalid pending directory')
    if not isinstance(token,str) or not re.fullmatch('[a-f0-9]{32}',token) or marker.is_symlink() or not marker.is_file() or marker.stat().st_size!=32 or marker.read_text(encoding='ascii')!=token:raise ValueError('pending PyTorch token mismatch')
    if record_tree(root,pending)!=lock:raise ValueError('pending PyTorch receipt changed')
    if proof.is_symlink():raise ValueError('invalid pending probe record')
    if req['op']=='torch_probe_pending':
        proof.unlink(missing_ok=True)
        result=execute(pending/'site')
        if record_tree(root,pending)!=lock:raise ValueError('bundle changed during execution probe')
        # Write only after the actual legacy tensor probe and re-verification.
        if (PROFILE527=='cu128' and result.get('gpu_probe527') is not True) or result.get('tensor',{}).get('passed') is not True or result['tensor'].get('pytorch_verified') is not True or result.get('selected_image_probe') is not True:raise ValueError('tensor verification failed')
        proof.write_text(json.dumps(dict(token=token,result=result)),encoding='utf8')
        return dict(result,installed=False,pending=token)
    if not proof.is_file() or proof.stat().st_size>65536:raise ValueError('pending PyTorch not probed')
    saved=json.loads(proof.read_text(encoding='utf8'));result=saved['result']
    if saved['token']!=token or (PROFILE527=='cu128' and result.get('gpu_probe527') is not True) or result.get('tensor',{}).get('passed') is not True or result['tensor'].get('pytorch_verified') is not True or result.get('selected_image_probe') is not True:raise ValueError('pending probe mismatch')
    target=root/'installed'
    if target.is_symlink():raise ValueError('invalid prior torch directory')
    # Called in a new worker after the probe process has exited. Preserve the
    # old verified install until the staged tree is ready to activate.
    backup=root/'previous286'
    if backup.exists() or backup.is_symlink():raise ValueError('previous activation still exists')
    if target.exists():target.rename(backup)
    try:pending.rename(target)
    except BaseException:
        if backup.exists():backup.rename(target)
        raise
    # Retain a recoverable old tree if process is killed between the renames.
    # On successful activation the new tree is already verified.
    if backup.exists():shutil.rmtree(backup)
    return dict(result,installed=True)

def recover_activation(root):
    target=root/'installed';backup=root/'previous286'
    if backup.is_symlink() or target.is_symlink():raise ValueError('invalid activation path')
    if not backup.exists():return
    if not backup.is_dir():raise ValueError('invalid activation backup')
    if not target.exists():
        # Interrupted before publication; keep old environment.
        backup.rename(target)
        return
    # Publication already happened. Revalidate new environment before discarding backup.
    record_tree(root,target)
    shutil.rmtree(backup)
