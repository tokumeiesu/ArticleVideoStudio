"""Desktop native NumPy, separate from the pure-wheel resolver.
Reuse Foundation's native-wheel preflight policy and exact numerical/IMAGE probes.
Only an explicitly approved, fixed PyPI wheel may run; this is NOT a sandbox.
The caller owns the per-job scratch directory and removes it after process exit.
"""
import base64,contextlib,hashlib,importlib,io,json,os,re,stat,sys,zipfile
from email.parser import BytesParser
from pathlib import Path
from urllib.parse import urlsplit,unquote
from _avs_packaging_e11c.tags import sys_tags,parse_tag
from _avs_packaging_e11c.utils import parse_wheel_filename
from _avs_packaging_e11c.specifiers import SpecifierSet
from _avs_packaging_e11c.markers import default_environment
from _avs_packaging_e11c.requirements import Requirement
from avs_dependencies_e11c import numpy_numeric_probe,numpy_tensor_probe,ImageTensorE11c4b
from avs_graph_e11c4c import _graph,_int,_png_pixels,mixed_dag_plan,selected_pixel_plan,builtin_pixel_dag,pixel_dag_probe,_has_resize448,resize_plan449,RESIZE448

# StudioSetupRecovery445 fixed NumPy version. Do not substitute an unpinned release.
VERSION='2.2.6'
MAX=128*1024**2
EXPANDED=512*1024**2

def supported_tags():
    if sys.platform not in ('linux','darwin','win32') or sys.implementation.name!='cpython' or not (3,10)<=sys.version_info[:2]<=(3,13):raise ValueError('desktop CPython 3.10–3.13 required')
    cp='cp%d%d'%sys.version_info[:2]
    return [t for t in sys_tags() if t.interpreter==cp and t.abi==cp and t.platform!='any']

def validate_descriptor(d):
    if not isinstance(d,dict) or set(d)!={'filename','version','sha256','size','url'} or d['version']!=VERSION or type(d['size']) is not int or not 1<=d['size']<=MAX or not re.fullmatch(r'[a-f0-9]{64}',d['sha256']) or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',d['filename']):raise ValueError('invalid fixed NumPy descriptor')
    name,version,_,tags=parse_wheel_filename(d['filename']);available=supported_tags()
    if name!='numpy' or str(version)!=VERSION or not set(available)&tags:raise ValueError('NumPy wheel ABI mismatch')
    u=urlsplit(d['url'])
    if u.scheme!='https' or u.netloc!='files.pythonhosted.org' or not u.path.startswith('/packages/') or u.query or u.fragment or unquote(u.path.rsplit('/',1)[-1])!=d['filename']:raise ValueError('NumPy wheel URL mismatch')
    return d

def select(raw):
    if raw['info']['name'].lower()!='numpy' or raw['info']['version']!=VERSION:raise ValueError('PyPI NumPy identity mismatch')
    if len(raw['urls'])>256:raise ValueError('NumPy candidate limit')
    ranks={t:i for i,t in enumerate(supported_tags())};candidates=[]
    for f in raw['urls']:
        if f.get('packagetype')!='bdist_wheel' or f.get('yanked') is not False:continue
        try:
            d=validate_descriptor(dict(filename=f['filename'],version=VERSION,sha256=f['digests']['sha256'],size=f['size'],url=f['url']))
            requires=f.get('requires_python') or raw['info'].get('requires_python') or ''
            if requires and not SpecifierSet(requires).contains('.'.join(map(str,sys.version_info[:3])),prereleases=True):continue
            tags=parse_wheel_filename(d['filename'])[3];rank=min(ranks[t] for t in tags if t in ranks);candidates.append((rank,d['filename'],d))
        except (KeyError,TypeError,ValueError):continue
    if not candidates:raise ValueError('No compatible fixed NumPy wheel for this CPython ABI')
    candidates.sort(key=lambda x:x[:2]);return candidates[0][2]

def check_archive(d,data,dest=None):
    validate_descriptor(d)
    if len(data)!=d['size'] or hashlib.sha256(data).hexdigest()!=d['sha256']:raise ValueError('NumPy wheel SHA256/size mismatch')
    _,_,_,filename_tags=parse_wheel_filename(d['filename']);meta_root=f'numpy-{VERSION}.dist-info'
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        rows=z.infolist();seen=set();total=0;native=0;files=set()
        if not 1<=len(rows)<=20000:raise ValueError('native wheel entry limit')
        for f in rows:
            parts=f.filename.rstrip('/').split('/');key='/'.join(parts).casefold();mode=stat.S_IFMT(f.external_attr>>16)
            if len(f.filename)>512 or any(not p or p in ('.','..') or p.endswith(('.', ' ')) or re.search(r'[\\:\x00-\x1f<>"|?*]',p) or re.fullmatch(r'(?i)(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\..*)?',p) for p in parts) or key in seen or mode not in (0,stat.S_IFREG,stat.S_IFDIR) or (mode==stat.S_IFDIR and not f.is_dir()):raise ValueError('unsafe native wheel entry')
            if parts[0] not in ('numpy','numpy.libs',meta_root) or any(p.endswith('.data') for p in parts) or f.filename.lower().endswith(('.pth','.exe','.bat','.cmd','.ps1','.pyc','.pyo')):raise ValueError('unexpected NumPy wheel content')
            seen.add(key);total+=f.file_size
            if total>EXPANDED or f.file_size>MAX:raise ValueError('native wheel expanded size limit')
            if not f.is_dir():files.add(f.filename)
            if re.search(r'\.(?:pyd|dll|dylib|so)(?:\.[0-9]+)*$',f.filename,re.I):native+=1
        if not native or native>256 or not {meta_root+'/METADATA',meta_root+'/WHEEL',meta_root+'/RECORD','numpy/__init__.py'}<=files:raise ValueError('NumPy native wheel metadata incomplete')
        folded_files={n.casefold() for n in files}
        if any('/'.join(n.split('/')[:i]).casefold() in folded_files for n in files for i in range(1,len(n.split('/')))):raise ValueError('wheel file/directory conflict')
        for n in ('METADATA','WHEEL'):
            if z.getinfo(meta_root+'/'+n).file_size>1024**2:raise ValueError('wheel metadata limit')
        m=BytesParser().parsebytes(z.read(meta_root+'/METADATA'));w=BytesParser().parsebytes(z.read(meta_root+'/WHEEL'))
        if m.get('Name','').lower()!='numpy' or m.get('Version')!=VERSION or w.get('Root-Is-Purelib','').lower()!='false' or set().union(*(parse_tag(t) for t in w.get_all('Tag',[])))!=filename_tags:raise ValueError('NumPy wheel identity/tag mismatch')
        requires=m.get('Requires-Python');env=default_environment();env['extra']=''
        if requires and not SpecifierSet(requires).contains(env['python_full_version'],prereleases=True):raise ValueError('Requires-Python mismatch')
        deps=m.get_all('Requires-Dist',[])
        if len(deps)>64 or any(len(r)>300 for r in deps) or any(not (r:=Requirement(raw)).marker or r.marker.evaluate(environment=env) for raw in deps):raise ValueError('active external dependencies not supported')
        if z.testzip() is not None:raise ValueError('native wheel CRC failure')
        if dest is not None:
            import shutil
            dest.mkdir(mode=0o700,exist_ok=False)
            for f in rows:
                p=dest.joinpath(*f.filename.rstrip('/').split('/'))
                if f.is_dir():p.mkdir(parents=True,exist_ok=True);continue
                p.parent.mkdir(parents=True,exist_ok=True)
                with z.open(f) as inp,p.open('xb') as out:shutil.copyfileobj(inp,out,1024*1024)
    return d

def cached(root,d):
    p=root/(d['sha256']+'.whl')
    if root.is_symlink() or p.is_symlink() or not p.is_file() or p.stat().st_size!=d['size']:raise ValueError('NumPy wheel cache missing or altered')
    data=p.read_bytes();check_archive(d,data);return data

def record(root):
    p=root/'receipt.json'
    if root.is_symlink() or p.is_symlink() or not p.is_file() or p.stat().st_size>16384:raise ValueError('NumPy not installed')
    d=validate_descriptor(json.loads(p.read_bytes()));cached(root,d);return d

def run_numpy(d,data,graph=None,custom=None,*,images=None):
    # Extract only into a fresh process-owned directory. Do not modify stdlib
    # or DAW venv. Windows loaded DLLs are removed by the parent after exit.
    dest=Path.cwd()/'numpy-job';check_archive(d,data,dest)
    if 'numpy' in sys.modules:raise ValueError('NumPy already loaded')
    sys.path.insert(0,str(dest));importlib.invalidate_caches()
    for key in ('OPENBLAS_NUM_THREADS','OMP_NUM_THREADS','MKL_NUM_THREADS'):os.environ[key]='2'
    with contextlib.redirect_stdout(sys.stderr):
        np=importlib.import_module('numpy')
        if not Path(np.__file__).resolve().is_relative_to(dest.resolve()) or np.__version__!=VERSION:raise ValueError('NumPy import origin/version mismatch')
        result=dict(ok=True,numeric=numpy_numeric_probe(np),tensor=numpy_tensor_probe(np),executed=True)
        result['selected_image_probe']=selected_tensor_trial(np,'numpy') and high_resolution_tensor_trial(np,'numpy')
        if graph is not None:result.update(tensor_graph(np,graph,images=images))
        if custom is not None:result.update(custom(np))
    return result

# Next309: extend only the trusted standard graph, not Foundation's custom
# IMAGE contract. Reuse its empty/invert and quantization semantics.
TENSOR_EDGE=1024
TENSOR_PIXELS=1024*1024

class BoundedImageTensor(ImageTensorE11c4b):
    def __init__(self,module,name,device='cpu',dimension_limit=TENSOR_EDGE):
        super().__init__(module,name)
        if dimension_limit not in (128,512,TENSOR_EDGE) or device not in ('cpu','mps') or (name=='numpy' and device!='cpu'):
            raise ValueError('unsupported IMAGE device or bound')
        self.device=device;self.dimension_limit=dimension_limit
    def check(self,x):
        m=self.m
        if self.name=='numpy':valid=isinstance(x,m.ndarray) and x.dtype==m.float32
        else:valid=isinstance(x,m.Tensor) and x.dtype==m.float32 and x.device.type==self.device and x.layout==m.strided
        if not valid or len(x.shape)!=4 or x.shape[0]!=1 or x.shape[3]!=3 or not all(1<=n<=self.dimension_limit for n in x.shape[1:3]):
            raise ValueError('IMAGE device/shape/dtype mismatch')
        if self.name=='numpy':good=m.isfinite(x).all() and (x>=0).all() and (x<=1).all()
        else:good=(m.isfinite(x).all() & (x>=0).all() & (x<=1).all()).item()
        if not good:raise ValueError('IMAGE values must be finite in [0,1]')
        return x
    def empty(self,w,h,c):
        if self.device=='cpu':return self.check(super().empty(w,h,c))
        rgb=[(c>>16 & 255)/255,(c>>8 & 255)/255,(c & 255)/255]
        return self.check(self.m.tensor(rgb,dtype=self.m.float32,device=self.device).expand(1,h,w,3).clone())
    def pixels(self,x):
        x=self.check(x);m=self.m
        if self.name=='numpy':return m.rint(x[0]*255).astype(m.uint8).tobytes()
        # No optional NumPy dependency or Python list per pixel. Copy exactly
        # the bytes of the live contiguous CPU uint8 tensor, never graph pointers.
        import ctypes
        buf=m.round(x[0]*255).to(device='cpu',dtype=m.uint8).contiguous()
        return ctypes.string_at(buf.data_ptr(),buf.numel())

def standard_tensor_plan(graph,images=None,*,limit=TENSOR_EDGE):
    if _has_resize448(graph):
        if images is not None and (not isinstance(images,dict) or not images):raise ValueError("selected image mapping mismatch")
        return resize_plan449(graph,{} if images is None else images,limit=limit)
    if images is not None:nodes,supplied,plan=selected_pixel_plan(graph,images,limit=limit)
    else:
        nodes,_,_=_graph(graph);supplied={}
        if any(n['class_type'] not in ('EmptyImage','ImageInvert','AVSBlendSolidImages','SaveImage') for n in nodes.values()):raise ValueError('unsupported tensor DAG node')
        plan=mixed_dag_plan(graph)
    shapes={};source_pixels=0
    for step in plan['steps']:
        k=step['id'];p=nodes[k]['inputs']
        if step['kind']=='python_image':
            w=_int(p['width'],1,limit,'width');h=_int(p['height'],1,limit,'height');source_pixels+=w*h
            if source_pixels>TENSOR_PIXELS:raise ValueError('tensor source pixel budget exceeded')
            shapes[k]=(w,h)
        else:shapes[k]=shapes[step['inputs'][0]]
    if sum(shapes[s['source']][0]*shapes[s['source']][1] for s in plan['outputs'])>TENSOR_PIXELS:
        raise ValueError('tensor output pixel budget exceeded')
    return nodes,supplied,plan

def tensor_graph(np,graph,backend='numpy',*,tensor=None,images=None):
    tensor=tensor if tensor is not None else BoundedImageTensor(np,backend)
    if _has_resize448(graph):return resize_tensor_graph449(tensor,graph,images)
    nodes,supplied,plan=standard_tensor_plan(graph,images,limit=getattr(tensor,'dimension_limit',128));vals={};outputs=[]
    uses={k:0 for k in nodes}
    for step in plan['steps']:
        for ref in step['inputs']:uses[ref]+=1
    for sink in plan['outputs']:uses[sink['source']]+=1
    def release(ref):
        uses[ref]-=1
        if uses[ref]==0:vals.pop(ref)
    for step in plan['steps']:
        k=step['id'];kind=step['kind'];refs=step['inputs'];p=nodes[k]['inputs']
        if k in supplied:
            w,h,pixels=supplied.pop(k)
            if backend=='numpy':x=np.frombuffer(pixels,dtype=np.uint8).astype(np.float32).reshape(1,h,w,3)/255
            elif backend=='torch':x=np.frombuffer(bytearray(pixels),dtype=np.uint8).to(device=getattr(tensor,'device','cpu'),dtype=np.float32).reshape(1,h,w,3)/255
            else:raise ValueError('unsupported tensor backend')
            vals[k]=tensor.check(x);del x,pixels
        elif kind=='python_image':vals[k]=tensor.empty(p['width'],p['height'],p['color'])
        elif kind=='python_invert':vals[k]=tensor.invert(vals[refs[0]])
        elif kind=='python_blend':
            a=tensor.check(vals[refs[0]]);b=tensor.check(vals[refs[1]]);weight=step['weight']
            if a.shape!=b.shape:raise ValueError('blend requires equal IMAGE shape')
            rnd=np.rint if backend=='numpy' else np.round
            vals[k]=tensor.check(np.floor((rnd(a*255)*(100-weight)+rnd(b*255)*weight+50)/100)/255)
            del a,b
        else:raise ValueError('unsupported native IMAGE stage')
        for ref in refs:release(ref)
    for sink in plan['outputs']:
        ref=sink['source'];img=tensor.check(vals[ref]);_,h,w,_=map(int,img.shape)
        outputs.append(dict(node=sink['id'],width=w,height=h,rgb=None,label=sink['label'],png=base64.b64encode(_png_pixels(w,h,tensor.pixels(img))).decode('ascii')))
        del img;release(ref)
    result=dict(outputs=outputs,tensor_backend=backend,comfy_tensor_nodes_verified=True,pytorch_verified=backend=='torch')
    if images is not None:
        expected=builtin_pixel_dag(graph,images)
        if [{k:v for k,v in o.items() if k!='rgb'} for o in outputs]!=expected:
            raise ValueError('selected IMAGE tensor/CPU reference mismatch')
        result['selected_image_verified']=True
    return result

def selected_tensor_trial(module,backend,*,tensor=None):
    q,_=pixel_dag_probe()
    q['workflow']['mix']=dict(class_type='AVSBlendSolidImages',inputs=dict(a=['a',0],b=['b',0],weight=37))
    q['workflow']['s2']=dict(class_type='SaveImage',inputs=dict(images=['mix',0],filename_prefix='Blend'))
    return tensor_graph(module,q['workflow'],backend=backend,tensor=tensor,images=q['images'])['selected_image_verified']

def high_resolution_tensor_trial(module,backend,*,tensor=None):
    w,h=1024,129
    # Nonconstant RGB, both selected input and a solid source, two outputs.
    graph={'a':dict(class_type='AVSLoadImage',inputs={}),
           'b':dict(class_type='EmptyImage',inputs=dict(width=w,height=h,batch_size=1,color=0x3579ab)),
           'mix':dict(class_type='AVSBlendSolidImages',inputs=dict(a=['a',0],b=['b',0],weight=37)),
           'inv':dict(class_type='ImageInvert',inputs=dict(image=['mix',0])),
           's':dict(class_type='SaveImage',inputs=dict(images=['mix',0],filename_prefix='HD blend')),
           's2':dict(class_type='SaveImage',inputs=dict(images=['inv',0],filename_prefix='HD invert'))}
    raw=(bytes(range(256))*((w*h*3+255)//256))[:w*h*3]
    return tensor_graph(module,graph,backend=backend,tensor=tensor,images={'a':dict(width=w,height=h,rgb_hex=raw.hex())})['selected_image_verified']

def dispatch(req,root,release,fetch,atomic_write):
    op=req['op']
    if op=='numpy_plan':
        try:d=record(root);reuse=True
        except (OSError,ValueError,KeyError,TypeError,zipfile.BadZipFile):d=select(release('numpy',VERSION));reuse=False
        return dict(ok=True,descriptor=d,cached=reuse,executed=False)
    if op=='numpy_status':return dict(ok=True,descriptor=record(root),executed=False)
    if op not in ('numpy_install','numpy_graph','numpy_pixel_graph') or req.get('approved') is not True:raise ValueError('explicit NumPy native code approval required')
    d=validate_descriptor(req['descriptor'])
    if op in ('numpy_graph','numpy_pixel_graph'):
        if d!=record(root):raise ValueError('NumPy receipt changed')
        if op=='numpy_pixel_graph':
            if set(req)!={'op','workflow','images','descriptor','approved'} or not isinstance(req['images'],dict) or not req['images']:raise ValueError('unexpected selected IMAGE fields')
            standard_tensor_plan(req['workflow'],req['images'])
            return run_numpy(d,cached(root,d),req['workflow'],images=req['images'])
        if 'images' in req:raise ValueError('use numpy_pixel_graph for selected images')
        standard_tensor_plan(req['workflow'])
        return run_numpy(d,cached(root,d),req['workflow'])
    if root.is_symlink():raise ValueError('NumPy cache link')
    root.mkdir(parents=True,exist_ok=True)
    try:
        if d!=record(root):raise ValueError('NumPy receipt mismatch')
        data=cached(root,d)
    except (OSError,ValueError,KeyError,TypeError,zipfile.BadZipFile):
        if d!=select(release('numpy',VERSION)):raise ValueError('fixed NumPy metadata changed; approve again')
        data=fetch(d['url'],MAX)
    result=run_numpy(d,data)
    # Only publish after actual numerical and tensor checks passed.
    atomic_write(root/(d['sha256']+'.whl'),data);atomic_write(root/'receipt.json',json.dumps(d,sort_keys=True).encode())
    return dict(result,descriptor=d,installed=True)


# Next449: native float32 standard resize. Keep the old RGB8 path and the
# existing fixed wheel approval, device and custom-node boundaries.
def resize_tensor449(tensor,img,geo):
    m=tensor.m;img=tensor.check(img);nw,nh,x,y,cw,ch,method=geo
    src=img[:,y:y+ch,x:x+cw,:]
    if (nw,nh)==(cw,ch):return tensor.check(src)
    if tensor.name=='torch':
        # Integer pixel-center mapping avoids float scale rounding at exact ties.
        if method=='nearest-exact':
            xs=((2*m.arange(nw,dtype=m.int64)+1)*cw)//(2*nw)
            ys=((2*m.arange(nh,dtype=m.int64)+1)*ch)//(2*nh)
            return tensor.check(src.index_select(1,ys.to(tensor.device)).index_select(2,xs.to(tensor.device)))
        options={} if method=='area' else {'align_corners':False}
        out=m.nn.functional.interpolate(src.permute(0,3,1,2),size=(nh,nw),mode=method,**options).permute(0,2,3,1)
        # Roundoff at the valid endpoints only; non-finite results remain invalid.
        if not m.isfinite(out).all().item() or (out< -1e-6).any().item() or (out>1+1e-6).any().item():raise ValueError('resize tensor range')
        return tensor.check(out.clamp(0,1))
    if method=='nearest-exact':
        xs=((2*m.arange(nw,dtype=m.int64)+1)*cw)//(2*nw)
        ys=((2*m.arange(nh,dtype=m.int64)+1)*ch)//(2*nh)
        return tensor.check(src[:,ys[:,None],xs[None,:],:])
    if method=='area':
        # Integrate the exact adaptive-pool bins on each axis. Accumulate in
        # float64 so subtraction of large nearby prefixes retains small values;
        # the public tensor remains float32, never an RGB8 intermediate.
        def average_axis(values,count,dst,axis):
            i=m.arange(dst,dtype=m.int64)
            start=i*count//dst;end=((i+1)*count+dst-1)//dst
            shape=list(values.shape);shape[axis]=1
            prefix=m.concatenate((m.zeros(shape,dtype=m.float64),m.cumsum(values,axis=axis,dtype=m.float64)),axis=axis)
            dims=[1]*values.ndim;dims[axis]=dst
            return (m.take(prefix,end,axis=axis)-m.take(prefix,start,axis=axis))/(end-start).reshape(dims)
        out=average_axis(average_axis(src,cw,nw,2),ch,nh,1).astype(m.float32)
        return tensor.check(out)
    def axis(n,d):
        z=m.clip((2*m.arange(d,dtype=m.int64)+1)*n-d,0,(n-1)*2*d)
        i=z//(2*d);f=(z%(2*d)).astype(m.float32)/m.float32(2*d)
        return i,m.minimum(i+1,n-1),f
    xa,xb,fx=axis(cw,nw);ya,yb,fy=axis(ch,nh)
    # Separate axes: no four full source gathers; preserve float32 intermediates.
    fx=fx[None,None,:,None];fy=fy[None,:,None,None]
    horizontal=src[:,:,xa,:]*(1-fx)+src[:,:,xb,:]*fx
    out=horizontal[:,ya,:,:]*(1-fy)+horizontal[:,yb,:,:]*fy
    if not m.isfinite(out).all() or (out< -1e-6).any() or (out>1+1e-6).any():raise ValueError('resize tensor range')
    return tensor.check(m.clip(out,0,1))

def resize_probe449(tensor,*,area=False):
    m=tensor.m
    # Known fractional pixels: distinguish a real interpolation from an RGB8
    # intermediate or a silent device fallback. Also check nearest-exact.
    raw=[0.,0.,0.,1.,1.,1.]
    if tensor.name=='numpy':x=m.array(raw,dtype=m.float32).reshape(1,1,2,3)
    else:x=m.tensor(raw,dtype=m.float32,device=tensor.device).reshape(1,1,2,3)
    for method,want in [('bilinear',[0.,.25,.75,1.]),('nearest-exact',[0.,0.,1.,1.])]:
        out=resize_tensor449(tensor,x,(4,1,0,0,2,1,method))
        values=out[0,0,:,0].tolist() if tensor.name=='numpy' else out[0,0,:,0].to('cpu').tolist()
        if len(values)!=4 or any(abs(v-e)>1e-6 for v,e in zip(values,want)):raise ValueError('native resize probe failed')
    if area:
        # An uneven reduction distinguishes area from bilinear and nearest.
        raw=[0.,0.,0.,.75,.75,.75,1.,1.,1.]
        if tensor.name=='numpy':y=m.array(raw,dtype=m.float32).reshape(1,1,3,3)
        else:y=m.tensor(raw,dtype=m.float32,device=tensor.device).reshape(1,1,3,3)
        out=resize_tensor449(tensor,y,(2,1,0,0,3,1,'area'))
        values=out[0,0,:,0].tolist() if tensor.name=='numpy' else out[0,0,:,0].to('cpu').tolist()
        if len(values)!=2 or any(abs(v-e)>1e-6 for v,e in zip(values,[.375,.875])):
            raise ValueError('native area resize probe failed')
    return True


def resize_tensor_graph449(tensor,graph,images):
    if images is not None and (not isinstance(images,dict) or not images):raise ValueError("selected image mapping mismatch")
    nodes,edges,order,shapes,params,sinks=resize_plan449(graph,{} if images is None else images,limit=tensor.dimension_limit)
    resize_probe449(tensor,area=any(n['class_type'] in RESIZE448 and n['inputs']['upscale_method']=='area' for n in nodes.values()))
    m=tensor.m;backend=tensor.name;uses={k:0 for k in shapes};vals={};outputs=[];sinkmap={k:(a,label) for k,a,label in sinks}
    for refs in edges.values():
        for a in refs:uses[a]+=1
    for k in order:
        kind=nodes[k]['class_type']
        if kind=='SaveImage':
            a,label=sinkmap[k];w,h=shapes[a];img=tensor.check(vals[a]);outputs.append(dict(node=k,width=w,height=h,rgb=None,label=label,png=base64.b64encode(_png_pixels(w,h,tensor.pixels(img))).decode('ascii')));del img
        else:
            p=params[k];w,h=shapes[k]
            if kind=='AVSLoadImage':
                raw=bytes.fromhex(p)
                if backend=='numpy':img=m.frombuffer(raw,dtype=m.uint8).astype(m.float32).reshape(1,h,w,3)/255
                else:img=m.frombuffer(bytearray(raw),dtype=m.uint8).to(device=tensor.device,dtype=m.float32).reshape(1,h,w,3)/255
            elif kind=='EmptyImage':img=tensor.empty(w,h,p)
            elif kind=='ImageInvert':img=tensor.invert(vals[p])
            elif kind=='AVSBlendSolidImages':
                a,b,weight=p; rnd=m.rint if backend=='numpy' else m.round
                # Preserve the existing AVS blend node's RGB8 contract.
                img=m.floor((rnd(vals[a]*255)*(100-weight)+rnd(vals[b]*255)*weight+50)/100)/255
            else:
                a,geo=p;img=resize_tensor449(tensor,vals[a],geo)
            vals[k]=tensor.check(img)
            if tuple(img.shape)!=(1,h,w,3):raise ValueError('resize plan/result shape mismatch')
            del img
        for a in edges[k]:
            uses[a]-=1
            if uses[a]==0:vals.pop(a)
    return dict(outputs=outputs,tensor_backend=backend,comfy_tensor_nodes_verified=True,pytorch_verified=backend=='torch',resize_tensor_verified449=True,resize_tensor_device449=tensor.device,resize_selected_input449=images is not None)
