"""OS-neutral locked-wheel dependency validation. No package code is imported here.
The adapter supplies wheel metadata and a PEP 508 target environment.
"""
from _avs_packaging_e11c.requirements import Requirement
from _avs_packaging_e11c.specifiers import SpecifierSet
from _avs_packaging_e11c.version import Version
from _avs_packaging_e11c.utils import canonicalize_name
from _avs_packaging_e11c.markers import default_environment


def validate(entries, metadata, environment=None, external_versions=None):
    external_versions = external_versions or {}
    env = dict(default_environment() if environment is None else environment)
    env['extra'] = ''
    edges = {name: [] for name in entries}
    for name, item in entries.items():
        if name not in metadata:
            raise ValueError('missing cached wheel metadata: ' + name)
        version = Version(item['version'])
        info = metadata[name]
        python = info['requires_python']
        if python != 'unspecified' and not SpecifierSet(python).contains(env['python_full_version'], prereleases=True):
            raise ValueError('Requires-Python mismatch: ' + name + ' ' + python)
        for raw in info['requires_dist']:
            req = Requirement(raw)
            if req.marker and not req.marker.evaluate(environment=env):
                continue
            if req.url or req.extras:
                raise ValueError('direct URL / requested extras unsupported: ' + raw)
            dep = canonicalize_name(req.name)
            if dep not in entries:
                if dep in external_versions and req.specifier.contains(Version(external_versions[dep]), prereleases=True):
                    continue
                raise ValueError('missing locked dependency: ' + name + ' -> ' + str(req))
            if not req.specifier.contains(Version(entries[dep]['version']), prereleases=True):
                raise ValueError('locked dependency version mismatch: ' + name + ' -> ' + str(req))
            if dep not in edges[name]:
                edges[name].append(dep)
    # Cycles may be valid metadata. Return SCC-safe closure, not a false install order.
    return {'packages': sorted(entries), 'edges': edges, 'python': env['python_full_version'],
            'platform': env['sys_platform'], 'validated': True, 'executed': False}


# Bounded, deterministic metadata-only backtracking. The transport is supplied by
# the host; no networking, filesystem writes or package imports occur here.
def discover(roots, catalog, releases, target, environment=None):
    import re
    from _avs_packaging_e11c.version import InvalidVersion
    env = dict(default_environment() if environment is None else environment)
    env['extra'] = ''
    if not isinstance(roots, list) or not 1 <= len(roots) <= 16:
        raise ValueError('1..16 root requirements required')
    if not isinstance(target, str) or not re.fullmatch(r'[a-zA-Z0-9_.-]{1,80}', target):
        raise ValueError('invalid target')
    if not isinstance(catalog, dict) or not isinstance(releases, dict) or len(catalog)>64 or len(releases)>64:
        raise ValueError('metadata search limit')
    pyver = env['python_full_version']; py_tag = 'py'+env['python_version'].replace('.',''); cp_tag = 'cp'+env['python_version'].replace('.','')
    class Need(Exception):
        def __init__(self, name, version=None): self.name, self.version = name, version
    class Unsupported(ValueError): pass
    def requirement(raw):
        if not isinstance(raw,str) or not 1<=len(raw)<=300: raise Unsupported('invalid requirement length')
        req=Requirement(raw)
        if req.marker and not req.marker.evaluate(environment=env): return None
        if req.url or req.extras: raise Unsupported('direct URL / requested extras unsupported: '+raw)
        name=canonicalize_name(req.name)
        if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',name): raise Unsupported('invalid package name')
        if target=='desktop-py3' and name in ('numpy','torch'): raise Unsupported('tensor runtime must be installed separately: '+name)
        return name,req.specifier
    initial=[x for raw in roots if (x:=requirement(raw)) is not None]
    if not initial: raise ValueError('no active root requirements for target')
    def compatible(file, name, version):
        try:
            f=file['filename']; sha=file['sha256']; size=file['size']; requires=file.get('requires_python') or ''
            if not isinstance(f,str) or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',f): return False
            parts=f[:-4].split('-')
            if len(parts) not in (5,6) or canonicalize_name(parts[0])!=name or parts[1]!=version: return False
            py,abi,plat=parts[-3:]
            return (abi=='none' and plat=='any' and bool(set(py.split('.')) & ({'py3'} if target=='desktop-py3' else {'py3',py_tag,cp_tag}))
                    and type(size) is int and 1<=size<=600000 and file.get('yanked') is False
                    and isinstance(sha,str) and bool(re.fullmatch(r'[a-fA-F0-9]{64}',sha))
                    and SpecifierSet(requires).contains(pyver,prereleases=True))
        except (KeyError,TypeError,ValueError,AttributeError): return False
    visits=0; last='no compatible pure wheel'
    def search(selected, constraints):
        nonlocal visits,last
        visits+=1
        if visits>512: raise ValueError('backtracking limit exceeded; narrow version constraints')
        if len(constraints)>32: raise ValueError('32-package lock limit exceeded')
        for name,(version,_) in selected.items():
            if not all(s.contains(version,prereleases=True) for s in constraints[name]):
                last='version conflict: '+name;return None
        pending=sorted(set(constraints)-set(selected))
        if not pending: return selected
        name=pending[0]
        if name not in catalog: raise Need(name)
        candidates=[]
        for version in catalog[name]:
            try:
                if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',version):continue
                v=Version(version)
            except (InvalidVersion,TypeError):continue
            if all(s.contains(v,prereleases=any(s.prereleases for s in constraints[name])) for s in constraints[name]):
                candidates.append((v,version))
        # Highest compatible stable release first. Limits never imply completeness.
        for _,version in sorted(candidates,reverse=True)[:24]:
            key=name+'=='+version
            if key not in releases: raise Need(name,version)
            r=releases[key]
            files=sorted((f for f in r['files'] if compatible(f,name,version)),key=lambda f:f['filename'])
            if not files:continue
            try:
                if not SpecifierSet(r.get('requires_python') or '').contains(pyver,prereleases=True):continue
                deps=[x for raw in r['requires_dist'] if (x:=requirement(raw)) is not None]
            except (Unsupported,ValueError) as exc:
                last=str(exc);continue
            new={n:list(v) for n,v in constraints.items()}
            for dep,spec in deps:new.setdefault(dep,[]).append(spec)
            found=search({**selected,name:(version,files[0])},new)
            if found is not None:return found
        last='no compatible candidate for '+name+' ('+', '.join(str(s) for s in constraints[name])+'); '+last[:240]
        return None
    constraints={}
    for name,spec in initial:constraints.setdefault(name,[]).append(spec)
    try: found=search({},constraints)
    except Need as need:
        return {'ok':True,'state':'metadata','name':need.name,'version':need.version,'executed':False}
    if found is None:raise ValueError(last+'; pure-wheel search is bounded')
    packages=[dict(name=n,version=v,filename=f['filename'],sha256=f['sha256'].lower()) for n,(v,f) in sorted(found.items())]
    return {'ok':True,'state':'draft','lock':{'schema':1,'target':target,'packages':packages},'validated':False,'executed':False,'source':'PyPI release metadata; wheel validation and trust review required'}


def parse_requirements(text, environment=None):
    """Read a conservative requirements.txt subset; never invoke pip or follow includes."""
    import re
    if not isinstance(text, str) or len(text.encode('utf-8')) > 64000 or '\x00' in text:
        raise ValueError('invalid requirements file or size limit')
    env = dict(default_environment() if environment is None else environment)
    env['extra'] = ''
    roots, skipped = [], []
    for line_no, raw in enumerate(text.removeprefix('\ufeff').splitlines(), 1):
        line = re.split(r'\s+#', raw.strip(), maxsplit=1)[0].strip()
        if not line or line.startswith('#'): continue
        if len(line)>300 or line.startswith('-') or line.endswith('\\'):
            raise ValueError(f'line {line_no}: pip options, includes and continuations unsupported')
        try:
            req = Requirement(line)
            if req.url or req.extras: raise ValueError('direct URLs and extras unsupported')
        except ValueError as ex:
            raise ValueError(f'line {line_no}: {ex}') from ex
        if req.marker and not req.marker.evaluate(environment=env):
            skipped.append(line_no); continue
        roots.append(str(req))
        if len(roots)>16: raise ValueError('16 active root requirement limit')
    if not roots: raise ValueError('no active requirements')
    return {'ok':True,'roots':roots,'skipped_lines':skipped,'executed':False}


def android_native_tags(filename, python_version, machine, api):
    """Conservative CPython-specific native candidate tags, not a loadability promise."""
    import re
    from _avs_packaging_e11c.utils import parse_wheel_filename
    _,_,_,tags=parse_wheel_filename(filename)
    cp='cp'+''.join(python_version.split('.')[:2])
    if machine not in ('aarch64','arm64') or type(api) is not int or api<21:return []
    return sorted(str(t) for t in tags if t.interpreter==cp and t.abi==cp
                  and (m:=re.fullmatch(r'android_(\d+)_arm64_v8a',t.platform))
                  and 21<=int(m.group(1))<=api)


def elf_arm64_report(data, page_size):
    """Check ELF64 little-endian AArch64 ET_DYN and PT_LOAD bounds/alignment."""
    import struct
    if page_size not in (4096,16384,65536): raise ValueError('unknown device page size')
    if len(data)<64 or data[:7]!=b'\x7fELF\x02\x01\x01':raise ValueError('not little-endian ELF64')
    typ,machine,version,_,off,_,_,ehsize,entsize,count,*_=struct.unpack_from('<HHIQQQIHHHHHH',data,16)
    if (typ,machine,version,ehsize,entsize)!=(3,183,1,64,56) or not 1<=count<=128 or off<64 or off+count*56>len(data):
        raise ValueError('not valid AArch64 shared object header')
    aligns=[]; loads=[]; dynamic=None
    for i in range(count):
        kind,flags,offset,vaddr,_,filesz,memsz,align=struct.unpack_from('<IIQQQQQQ',data,off+i*56)
        if kind==2:
            if dynamic is not None or offset+filesz>len(data) or filesz%16:raise ValueError("invalid PT_DYNAMIC")
            dynamic=(offset,filesz)
        if kind!=1:continue
        if filesz>memsz or offset+filesz>len(data) or align<page_size or align&(align-1) or offset%align!=vaddr%align:
            raise ValueError('ELF PT_LOAD bounds or page alignment mismatch')
        aligns.append(align);loads.append((offset,vaddr,filesz))
    if not aligns:raise ValueError('ELF has no load segments')
    needed=[]
    if dynamic:
        off,size=dynamic;strings=None;strings_size=None;indices=[]
        if size>1024*1024:raise ValueError('ELF dynamic table limit')
        for i in range(off,off+size,16):
            tag,val=struct.unpack_from('<qQ',data,i)
            if tag==0:break
            if tag==1:indices.append(val)
            if tag==5:strings=val
            if tag==10:strings_size=val
        if indices:
            if strings is None or strings_size is None or len(indices)>128:raise ValueError('ELF dependency string table invalid')
            match=[o+strings-v for o,v,n in loads if v<=strings and strings+strings_size<=v+n]
            if len(match)!=1:raise ValueError('ELF dependency string table unmapped')
            start=match[0]
            for index in indices:
                if index>=strings_size:raise ValueError('ELF dependency string index invalid')
                end=data.find(b'\0',start+index,min(start+strings_size,start+index+256))
                if end<0:raise ValueError('ELF dependency string invalid')
                dep=data[start+index:end].decode('ascii')
                if not dep or '/' in dep or '\\' in dep:raise ValueError('ELF dependency must use library name')
                needed.append(dep)
    return {'load_segments':len(aligns),'minimum_alignment':min(aligns),'aligned_16k':min(aligns)>=16384,'needed':needed}


def inspect_android_wheel(filename, data, sha256, python_version, machine, api, page_size):
    """Read-only bounded native-wheel preflight; does not extract, import or dlopen."""
    import hashlib, io
    if not 1<=len(data)<=600000 or not isinstance(sha256,str) or hashlib.sha256(data).hexdigest()!=sha256.lower():raise ValueError('wheel SHA256 mismatch or size limit')
    return _inspect_native_archive(filename,io.BytesIO(data),sha256,python_version,machine,api,page_size,False)


def _inspect_native_archive(filename, source, sha256, python_version, machine, api, page_size, large):
    import re, zipfile, stat
    from email.parser import BytesParser
    from _avs_packaging_e11c.utils import parse_wheel_filename
    from _avs_packaging_e11c.tags import parse_tag
    if not isinstance(filename,str) or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',filename):raise ValueError('invalid wheel filename')
    name,version,_,filename_tags=parse_wheel_filename(filename)
    tags=android_native_tags(filename,python_version,machine,api)
    if not tags:raise ValueError('no supported Android CPython ARM64 wheel tag')
    with zipfile.ZipFile(source) as z:
        seen=set();total=0;libs=[];meta=[]
        if len(z.infolist())>(20000 if large else 2048):raise ValueError('wheel entry limit')
        for f in z.infolist():
            parts=f.filename.rstrip('/').split('/')
            if len(f.filename)>512 or any(not p or p in ('.','..') or '\\' in p or ':' in p for p in parts) or f.filename in seen or stat.S_ISLNK(f.external_attr>>16):raise ValueError('unsafe wheel entry')
            seen.add(f.filename);total+=f.file_size
            if total>(512*1024**2 if large else 8000000) or f.file_size>(128*1024**2 if large else 2000000):raise ValueError('expanded wheel size limit')
            if f.filename.endswith('.dist-info/METADATA'):meta.append(f.filename)
            if f.filename.lower().endswith(('.dll','.dylib','.pyd','.exe','.pth')) or any(p.endswith('.data') for p in parts):raise ValueError('unsupported wheel content')
            if re.search(r'\.so(?:\.[0-9]+)*$',f.filename):
                if len(libs)>=(128 if large else 64):raise ValueError('native library count limit')
                libs.append(dict(path=f.filename,**elf_arm64_report(z.read(f),page_size)))
        if not libs or len(meta)!=1:raise ValueError('missing native library or ambiguous metadata')
        base=meta[0].rsplit('/',1)[0]
        if base+'/WHEEL' not in seen or base+'/RECORD' not in seen or z.testzip() is not None:raise ValueError('wheel metadata/CRC failure')
        m=BytesParser().parsebytes(z.read(meta[0]));w=BytesParser().parsebytes(z.read(base+'/WHEEL'))
        if canonicalize_name(m.get('Name',''))!=name or Version(m.get('Version',''))!=version or w.get('Root-Is-Purelib','').lower()!='false':raise ValueError('wheel identity mismatch')
        internal=set().union(*(parse_tag(t) for t in w.get_all('Tag',[])))
        if internal!=filename_tags:raise ValueError('wheel internal tag mismatch')
        requires=m.get('Requires-Python')
        if requires and not SpecifierSet(requires).contains(python_version,prereleases=True):raise ValueError('Requires-Python mismatch')
        if large and (len(m.get_all('Requires-Dist',[]))>64 or any(len(x)>300 for x in m.get_all('Requires-Dist',[]))):raise ValueError('dependency metadata limit')
        return {'ok':True,'requires_dist':m.get_all('Requires-Dist',[]),'name':str(name),'version':str(version),'sha256':sha256.lower(),'compatible_tags':tags,'device_api':api,'page_size':page_size,'libraries':libs,'static_preflight':True,'installed':False,'executed':False,'loadability_verified':False}


# File-backed native wheel route. No code runs during preflight or extraction.
NATIVE_WHEEL_MAX=128*1024**2

def inspect_native_file(path, filename, sha256, python_version, machine, api, page_size):
    import hashlib, re
    if not isinstance(sha256,str) or not re.fullmatch(r'[a-fA-F0-9]{64}',sha256):raise ValueError('invalid SHA256')
    with open(path,'rb') as source:
        h=hashlib.sha256();size=0
        while chunk:=source.read(1024*1024):
            size+=len(chunk)
            if size>NATIVE_WHEEL_MAX:raise ValueError('native wheel 128 MiB limit')
            h.update(chunk)
        if not size or h.hexdigest()!=sha256.lower():raise ValueError('wheel SHA256 mismatch')
        source.seek(0)
        return _inspect_native_archive(filename,source,sha256,python_version,machine,api,page_size,True)

def extract_native_file(path, dest, filename, sha256, python_version, machine, api, page_size):
    import hashlib, zipfile, shutil
    from pathlib import Path
    dest=Path(dest)
    # The app-private input is owned by the serialized adapter. Verify the same
    # open archive before extraction, not an externally writable picker path.
    with open(path,'rb') as source:
        h=hashlib.sha256();size=0
        while chunk:=source.read(1024*1024):
            size+=len(chunk)
            if size>NATIVE_WHEEL_MAX:raise ValueError('native wheel 128 MiB limit')
            h.update(chunk)
        if not size or h.hexdigest()!=sha256.lower():raise ValueError('wheel SHA256 mismatch')
        source.seek(0);report=_inspect_native_archive(filename,source,sha256,python_version,machine,api,page_size,True)
        if report['name']!='numpy':raise ValueError('native import trial is limited to NumPy')
        env=default_environment();env['extra']=''
        if any(not (r:=Requirement(raw)).marker or r.marker.evaluate(environment=env) for raw in report['requires_dist']):raise ValueError('active external dependencies are not installed by this trial')
        source.seek(0);dest.mkdir(mode=0o700,parents=False,exist_ok=False)
        try:
            with zipfile.ZipFile(source) as z:
                for f in z.infolist():
                    parts=f.filename.rstrip('/').split('/')
                    if parts[0] not in ('numpy','numpy.libs') and not (parts[0].startswith('numpy-') and parts[0].endswith('.dist-info')):raise ValueError('unexpected NumPy wheel root')
                    target=dest.joinpath(*parts)
                    if f.is_dir():target.mkdir(parents=True,exist_ok=True);continue
                    target.parent.mkdir(parents=True,exist_ok=True)
                    with z.open(f) as inp,target.open('xb') as out:shutil.copyfileobj(inp,out,1024*1024)
            report['installed']=True;return report
        except BaseException:
            shutil.rmtree(dest);raise

def numpy_numeric_probe(np):
    a=np.array([[1.,2.],[3.,4.]],dtype=np.float64)
    b=np.array([[5.,6.],[7.,8.]],dtype=np.float64)
    product=a@b
    if product.tolist()!=[[19.,22.],[43.,50.]] or float(np.sum(a))!=10.0 or not np.allclose(np.linalg.solve(a,np.array([5.,11.])),[1.,2.]):
        raise ValueError('NumPy numerical trial failed')
    return {'numpy_version':str(np.__version__),'matrix':product.tolist(),'sum':10.0,'linear_solve':[1.,2.],'executed':True,'loadability_verified':True}


def numpy_tensor_probe(np):
    """Real float32 BHWC operations, not a PyTorch substitute or ComfyUI runtime."""
    x=np.arange(24,dtype=np.float32).reshape(1,2,4,3)/np.float32(23)
    inverted=np.float32(1)-x
    cropped=inverted[:, :, 1:3, :]
    weights=np.array([0.25,0.5,0.25],dtype=np.float32)
    gray=np.sum(cropped*weights,axis=-1,keepdims=True)
    rgb=np.broadcast_to(gray,(1,2,2,3)).copy()
    nchw=np.transpose(rgb,(0,3,1,2)).copy()
    restored=np.transpose(nchw,(0,2,3,1))
    expected=np.array([[19/23,16/23],[7/23,4/23]],dtype=np.float32)
    if (rgb.shape!=(1,2,2,3) or nchw.shape!=(1,3,2,2) or rgb.dtype!=np.float32
        or not np.all(np.isfinite(rgb)) or not np.allclose(gray[0,:,:,0],expected,atol=1e-6)
        or not np.array_equal(restored,rgb)):
        raise ValueError('NumPy tensor trial failed')
    return {'backend':'numpy','dtype':'float32','input_shape':list(x.shape),'output_shape':list(rgb.shape),
            'nchw_shape':list(nchw.shape),'operations':['invert','crop','broadcast','reduce','transpose'],
            'passed':True,'pytorch_verified':False,'comfy_tensor_nodes_verified':False}


def torch_tensor_probe(torch):
    """Reference for a real PyTorch backend; caller must supply an actual imported torch.
    Not invoked by the Android NumPy path. No model or CUDA context is loaded.
    """
    with torch.inference_mode():
        x=torch.arange(24,dtype=torch.float32,device='cpu').reshape(1,2,4,3)/23
        cropped=(1-x)[:,:,1:3,:]
        weights=torch.tensor([.25,.5,.25],dtype=torch.float32,device='cpu')
        gray=(cropped*weights).sum(dim=-1,keepdim=True)
        rgb=gray.expand(1,2,2,3).contiguous()
        nchw=rgb.permute(0,3,1,2).contiguous()
        expected=torch.tensor([[19/23,16/23],[7/23,4/23]],dtype=torch.float32,device='cpu')
        if (tuple(rgb.shape)!=(1,2,2,3) or tuple(nchw.shape)!=(1,3,2,2)
            or rgb.dtype!=torch.float32 or not torch.isfinite(rgb).all().item()
            or not torch.allclose(gray[0,:,:,0],expected,atol=1e-6)
            or not torch.equal(nchw.permute(0,2,3,1),rgb)):
            raise ValueError('PyTorch tensor trial failed')
        return {'backend':'torch','version':str(torch.__version__),'device':'cpu','dtype':'float32',
                'input_shape':list(x.shape),'output_shape':list(rgb.shape),'nchw_shape':list(nchw.shape),
                'passed':True,'pytorch_verified':True,'comfy_tensor_nodes_verified':False}


class ImageTensorE11c4b:
    """Bounded IMAGE contract (BHWC float32 CPU, batch=1). Not a full ComfyUI backend."""
    def __init__(self, module, name):
        if name not in ('numpy','torch') or module.__name__ != name:
            raise ValueError('real numpy or torch module required')
        self.m=module; self.name=name
    def check(self, x):
        m=self.m
        if self.name=='numpy':
            valid=isinstance(x,m.ndarray) and x.dtype==m.float32
        else:
            valid=isinstance(x,m.Tensor) and x.dtype==m.float32 and x.device.type=='cpu' and x.layout==m.strided
        if not valid or len(x.shape)!=4 or x.shape[0]!=1 or x.shape[3]!=3 or not all(1<=n<=128 for n in x.shape[1:3]):
            raise ValueError('IMAGE requires CPU float32 [1,H,W,3], H/W <=128')
        if self.name=='numpy': good=m.isfinite(x).all() and (x>=0).all() and (x<=1).all()
        else: good=(m.isfinite(x).all() & (x>=0).all() & (x<=1).all()).item()
        if not good: raise ValueError('IMAGE values must be finite in [0,1]')
        return x
    def empty(self,w,h,c):
        rgb=[(c>>16 & 255)/255,(c>>8 & 255)/255,(c & 255)/255];m=self.m
        if self.name=='numpy': return m.broadcast_to(m.array(rgb,dtype=m.float32),(1,h,w,3)).copy()
        return m.tensor(rgb,dtype=m.float32,device='cpu').expand(1,h,w,3).clone()
    def invert(self,x): return self.check(1-self.check(x))
    def pixels(self,x):
        x=self.check(x);m=self.m
        if self.name=='numpy': return m.rint(x[0]*255).astype(m.uint8).tobytes()
        # No NumPy dependency for the torch path.
        return bytes(m.round(x[0]*255).to(m.uint8).flatten().tolist())


def torch_wheel_candidates(files, python_version, machine, api):
    """Metadata-only diagnostic. Never downloads or installs native code."""
    import re
    from _avs_packaging_e11c.utils import parse_wheel_filename
    if not isinstance(files,list) or len(files)>256:raise ValueError('wheel candidate count limit')
    matches=[]; rejected={}; seen=set()
    for item in files:
        if not isinstance(item,dict):raise ValueError('invalid wheel metadata')
        filename=item.get('filename'); sha=item.get('sha256'); size=item.get('size')
        if not isinstance(filename,str) or len(filename)>240 or not isinstance(sha,str) or not re.fullmatch(r'[a-fA-F0-9]{64}',sha) or type(size) is not int or size<=0 or type(item.get('yanked')) is not bool:raise ValueError('invalid wheel metadata')
        if filename in seen:raise ValueError('duplicate wheel metadata')
        seen.add(filename)
        name,version,_,_=parse_wheel_filename(filename)
        if name!='torch':raise ValueError('unexpected distribution')
        reason=None
        if item['yanked']:reason='withdrawn'
        elif not android_native_tags(filename,python_version,machine,api):reason='incompatible_android_abi'
        elif item.get('requires_python') and not SpecifierSet(item['requires_python']).contains(python_version,prereleases=True):reason='incompatible_python'
        elif size>NATIVE_WHEEL_MAX:reason='exceeds_current_transfer_limit'
        if reason:rejected[reason]=rejected.get(reason,0)+1
        else:matches.append({'filename':filename,'version':str(version),'sha256':sha.lower(),'size':size})
    return {'ok':True,'state':'candidate_only' if matches else 'no_compatible_candidate','python':python_version,'machine':machine,'android_api':api,'candidates':matches,'rejected':rejected,'installed':False,'executed':False,'pytorch_verified':False,'note':'Metadata only; PyTorch installation and dependency closure are not implemented.'}
