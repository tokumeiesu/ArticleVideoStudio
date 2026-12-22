"""OS-independent bounded ComfyUI subset. The adapter supplies the cache and lock validation.
External code runs with the worker's privileges; this module is not a sandbox.
"""
import base64, hashlib, io, os, re, struct, sys, zipfile, zlib
from email.parser import BytesParser
from importlib import metadata
from pathlib import Path

SUPPORTED = {'EmptyImage', 'ImageInvert', 'SaveImage'}


DEPENDENCIES = {
    'CheckpointLoaderSimple': ('torch', 'safetensors'),
    'UNETLoader': ('torch', 'safetensors'),
    'CLIPLoader': ('torch', 'transformers'),
    'VAELoader': ('torch', 'safetensors'),
    'CLIPTextEncode': ('torch', 'transformers'),
    'KSampler': ('torch',), 'KSamplerAdvanced': ('torch',),
    'EmptyLatentImage': ('torch',), 'VAEDecode': ('torch',),
    'VAEEncode': ('torch',), 'LoadImage': ('pillow',),
}


def _int(v, lo, hi, label):
    if type(v) is not int or not lo <= v <= hi: raise ValueError('invalid ' + label)
    return v


def _graph(graph):
    if not isinstance(graph, dict) or not 1 <= len(graph) <= 128:
        raise ValueError('workflow must contain 1..128 API nodes')
    nodes = {}
    for k, n in graph.items():
        if not isinstance(k, str) or not re.fullmatch(r'[A-Za-z0-9_:-]{1,64}', k): raise ValueError('invalid node ID')
        if not isinstance(n, dict) or not isinstance(n.get('class_type'), str) or not 1 <= len(n['class_type']) <= 128 or not isinstance(n.get('inputs'), dict) or len(n['inputs']) > 64:
            raise ValueError('invalid node: ' + k)
        nodes[k] = n
    edges = {}
    for k,n in nodes.items():
        links = []
        for v in n['inputs'].values():
            # Comfy API links use [node id, output index]. Unknown arrays are rejected conservatively.
            if isinstance(v,list):
                if len(v)!=2 or not isinstance(v[0],str) or v[0] not in nodes or type(v[1]) is not int or not 0<=v[1]<=63:
                    raise ValueError('invalid link at ' + k)
                links.append(v[0])
        edges[k] = links
    order=[]; visiting=set(); done=set()
    def visit(k):
        if k in visiting: raise ValueError('cycle at '+k)
        if k in done: return
        visiting.add(k)
        for v in edges[k]: visit(v)
        visiting.remove(k); done.add(k); order.append(k)
    for k in nodes: visit(k)
    return nodes,edges,order


def _api_plan(graph):
    nodes,edges,order = _graph(graph)
    blocked = [{'id':k,'type':n['class_type'],'reason':'backend unavailable' if n['class_type'] in DEPENDENCIES else 'unknown or unsupported node'} for k,n in nodes.items() if n['class_type'] not in SUPPORTED]
    needed=sorted({p for n in nodes.values() for p in DEPENDENCIES.get(n['class_type'],())})
    outputs=[k for k,n in nodes.items() if n['class_type']=='SaveImage']
    if not 1<=len(outputs)<=4: blocked.append({'reason':'requires 1..4 SaveImage outputs'})
    if not blocked:
        # Use the exact same input validation as execution without creating any PNG.
        try: _evaluate(nodes,order,False)
        except ValueError as ex: blocked.append({'reason':str(ex)})
    return {'ok':True,'kind':'api','nodes':len(nodes),'order':order,'runnable':not blocked,'blocked':blocked,'dependency_hints':_package_inventory(needed),'executed':False}


def _evaluate(nodes,order,encode):
    values={}; output=[]
    def image_link(v):
        if not isinstance(v,list) or len(v)!=2 or v[1]!=0 or v[0] not in values: raise ValueError('expected IMAGE output 0')
        return values[v[0]]
    for k in order:
        n=nodes[k]; t=n['class_type']; p=n['inputs']
        if t=='EmptyImage':
            if set(p)!={'width','height','batch_size','color'}: raise ValueError('EmptyImage requires exact inputs')
            w=_int(p['width'],1,1024,'width'); h=_int(p['height'],1,1024,'height'); _int(p['batch_size'],1,1,'batch_size'); color=_int(p['color'],0,0xffffff,'color')
            values[k]=(w,h,color)
        elif t=='ImageInvert':
            if set(p)!={'image'}: raise ValueError('ImageInvert requires image')
            w,h,c=image_link(p['image']); values[k]=(w,h,c^0xffffff)
        elif t=='SaveImage':
            if set(p)!={'images','filename_prefix'}: raise ValueError('SaveImage requires images and filename_prefix')
            prefix=p['filename_prefix']
            # No user-supplied file path is used; the host chooses the actual output filename.
            if not isinstance(prefix,str) or not 1<=len(prefix)<=80 or not re.fullmatch(r'[\w .-]+',prefix) or prefix in ('.','..'): raise ValueError('unsafe filename_prefix')
            w,h,c=image_link(p['images'])
            result={'node':k,'width':w,'height':h,'rgb':c,'label':prefix}
            if encode: result['png']=base64.b64encode(_png(w,h,c)).decode('ascii')
            output.append(result)
        else: raise ValueError('unsupported node')
    if not 1<=len(output)<=4: raise ValueError('requires 1..4 outputs')
    return output


def _png(w,h,c):
    def chunk(kind,data): return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
    rgb=c.to_bytes(3,'big'); raw=(b'\0'+rgb*w)*h
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,6))+chunk(b'IEND',b'')


def _png_pixels(w,h,pixels):
    if len(pixels)!=w*h*3:raise ValueError('invalid RGB length')
    def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
    raw=b''.join(b'\0'+pixels[y*w*3:(y+1)*w*3] for y in range(h))
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,6))+chunk(b'IEND',b'')


def _package_inventory(names):
    result=[]
    for name in names:
        try: version=metadata.version(name)
        except metadata.PackageNotFoundError: version=None
        result.append({'name':name,'metadata_version':version,'execution_verified':False})
    return result


def _normalize(name):
    if not isinstance(name,str) or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_.-]{0,79}',name): raise ValueError('invalid package name')
    return re.sub(r'[-_.]+','-',name).lower()


def _wheel_check(p,data):
    if not p['pure_candidate']: raise ValueError('native or incompatible wheel: staging disabled')
    if not 1<=len(data)<=600000 or hashlib.sha256(data).hexdigest()!=p['sha256']: raise ValueError('wheel SHA256 mismatch or size limit')
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        entries=z.infolist(); seen=set(); total=0
        if len(entries)>2048: raise ValueError('too many wheel entries')
        for f in entries:
            parts=f.filename.rstrip('/').split('/')
            if any(not x or x in ('.','..') or '\\' in x or ':' in x for x in parts) or f.filename in seen: raise ValueError('unsafe wheel entry')
            if (f.external_attr>>16)&0o170000==0o120000: raise ValueError('wheel symlink')
            seen.add(f.filename); total+=f.file_size
            if total>8000000 or f.file_size>2000000: raise ValueError('wheel expanded size limit')
            if f.filename.lower().endswith(('.so','.dll','.dylib','.pyd','.pth','.exe')) or any(x.endswith('.data') for x in parts): raise ValueError('wheel contains unsupported native/startup/data content')
        meta=[f for f in seen if f.endswith('.dist-info/METADATA') and f.count('/')==1]
        if len(meta)!=1: raise ValueError('missing or ambiguous wheel metadata')
        base=meta[0].rsplit('/',1)[0]; wheel=base+'/WHEEL'
        if wheel not in seen or base+'/RECORD' not in seen: raise ValueError('wheel metadata incomplete')
        if z.testzip() is not None: raise ValueError('wheel CRC failure')
        m=BytesParser().parsebytes(z.read(meta[0])); w=BytesParser().parsebytes(z.read(wheel))
        if _normalize(m.get('Name'))!=p['name'] or m.get('Version')!=p['version'] or w.get('Root-Is-Purelib','').lower()!='true': raise ValueError('wheel metadata identity mismatch')
        tags=w.get_all('Tag',[])
        # Adapter validates the interpreter tags for its target; this engine checks
        # archive identity without hard-coding Android or a CPython minor version.
        py,abi,plat=p['filename'][:-4].split('-')[-3:]
        expected={f'{a}-{b}-{c}' for a in py.split('.') for b in abi.split('.') for c in plat.split('.')}
        actual=set()
        for tag in tags:
            parts=tag.split('-')
            if len(parts)!=3:raise ValueError('invalid wheel internal tag')
            actual.update(f'{a}-{b}-{c}' for a in parts[0].split('.') for b in parts[1].split('.') for c in parts[2].split('.'))
        if abi!='none' or plat!='any' or not actual or actual!=expected:raise ValueError('wheel internal tags unsupported or filename mismatch')
        python=str(m.get('Requires-Python','unspecified')); deps=[str(x) for x in m.get_all('Requires-Dist',[])]
        if len(python)>200 or len(deps)>32 or any(len(x)>300 for x in deps):raise ValueError('wheel dependency metadata exceeds limits')
        return {'requires_python':python, 'requires_dist':deps}


def execute_custom(req, root, entries, tensor=None, plan_versions=None, runtime_versions475=None, extras477=None):
    if runtime_versions475 is not None and (tensor is None or tensor.name!='torch' or req.get('op')!='custom_execute' or runtime_versions475.get('torch')!=tensor.m.__version__):raise ValueError('invalid extension runtime versions')
    if plan_versions is not None and req.get("op") != "custom_plan": raise ValueError("metadata versions are plan-only")
    import importlib
    import importlib.util
    import math
    import zipimport
    root = Path(root)
    module = req.get('module')
    if not isinstance(module,str) or not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]{0,79}',module):
        raise ValueError('custom node module must be a top-level Python package name')
    nodes, edges, order = _graph(req.get('workflow'))
    audio470=audio_graph470(nodes,edges)
    file471=req.get('audio_file471',False)
    if type(file471) is not bool or (file471 and not audio470):raise ValueError('invalid AUDIO file transport')
    # Resolve before importing third-party code; only the job's fixed output name is used.
    audio_path471=Path.cwd()/'avs-audio471.wav' if file471 else None
    audio_seconds471=180 if file471 else 15
    def check_audio471(value,t):return checked_audio470(value,t,audio_seconds471)
    if audio470 and (tensor.name if tensor else next(iter(plan_versions or {}),None))!='torch':raise ValueError('AUDIO requires PyTorch')
    mixed450=any(n['class_type'] in CUSTOM_STANDARD450 for n in nodes.values())
    selected450={}
    device453=req.get('device','cpu')
    if device453 not in ('cpu','mps'):raise ValueError('unsupported custom IMAGE device')
    if device453!='cpu' and not (mixed450 or audio470):raise ValueError('Metal requires mixed IMAGE or AUDIO graph')
    if audio470 and tensor and getattr(tensor,'device','cpu')!=device453:raise ValueError('custom AUDIO device receipt mismatch')
    edge451=req.get('mixed_edge451',128)
    if type(edge451) is not int or edge451 not in (128,512):raise ValueError('invalid mixed IMAGE edge')
    if 'mixed_edge451' in req and not mixed450:raise ValueError('mixed IMAGE edge requires mixed graph')
    if mixed450:
        backend=tensor.name if tensor else next(iter(plan_versions or {}),None)
        if backend not in ('numpy','torch'):raise ValueError('mixed IMAGE nodes require NumPy or PyTorch')
        if device453!='cpu' and backend!='torch':raise ValueError('Metal requires PyTorch')
        if tensor and getattr(tensor,'device','cpu')!=device453:raise ValueError('custom IMAGE device receipt mismatch')
        selected450=custom_image_plan450(nodes,edges,req.get('images',{}),limit=edge451)
        if tensor:
            from native_numpy import BoundedImageTensor,resize_probe449
            tensor=BoundedImageTensor(tensor.m,tensor.name,device=device453,dimension_limit=edge451)
            resize_probe449(tensor,area=any(n['class_type'] in RESIZE448 and n['inputs']['upscale_method']=='area' for n in nodes.values()))
    elif 'images' in req:raise ValueError('unexpected selected images')
    types = sorted({n['class_type'] for n in nodes.values()} - SUPPORTED - CUSTOM_STANDARD450 - {'SaveAudio'})
    if not types or len(types)>32: raise ValueError('requires 1..32 custom node types')
    if any(t in DEPENDENCIES for t in types): raise ValueError('torch/native ComfyUI nodes not supported by this worker')
    save_ids452=[k for k in order if nodes[k]['class_type']=='SaveImage']
    if not audio470 and not 1<=len(save_ids452)<=(4 if mixed450 or not (tensor or plan_versions is not None) else 1): raise ValueError('invalid SaveImage count (mixed: 1..4; legacy tensor: 1)')
    wheels=[]; origins=[]; infos={}; owners={}
    for p in entries.values():
        if not _cached(p,root): raise ValueError('missing verified cached wheel: '+p['name'])
        path=root/(p['sha256']+'.whl')
        info=_wheel_check(p,path.read_bytes())
        if extras477 is not None:
            from torch_extensions475 import pure_metadata477
            info=pure_metadata477(path,info)
        infos[p['name']]=info
        with zipfile.ZipFile(path) as z:
            for item in z.namelist():
                top=item.split('/')[0]; top=top.removesuffix('.py') if '/' not in item else top
                if not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*',top):continue
                if top in owners and owners[top]!=p['name']:raise ValueError('wheel import namespace collision: '+top)
                owners[top]=p['name']
        if any(top in sys.modules or top in getattr(sys,'stdlib_module_names',()) or top.startswith('_avs_') or top in ('avs_dependencies_e11c','avs_graph_e11c4c','avs_worker_e10a') for top in owners):raise ValueError('wheel shadows runtime module')
        wheels.append(str(path))
        try:
            if zipimport.zipimporter(str(path)).find_spec(module): origins.append(str(path))
        except ImportError: pass
    if extras477 is not None or any(v['requires_dist'] or v['requires_python']!='unspecified' for v in infos.values()):
        from avs_dependencies_e11c import validate
        versions=(runtime_versions475 if runtime_versions475 is not None else {tensor.name:tensor.m.__version__}) if tensor else plan_versions
        if extras477 is not None:
            from torch_extensions475 import validate477
            validate477(entries,infos,versions,extras477)
        else:validate(entries,infos,external_versions=versions)
    if len(origins)!=1: raise ValueError('custom module must exist in exactly one cached wheel')
    result={'ok':True,'kind':'custom','order':order,'custom_types':types,'wheel_sha256':[p['sha256'] for p in entries.values()], 'executed':False,'runnable':False,'requires_trust':True}
    if audio470:result.update(audio_contract470=True,audio_sink470=audio470,audio_file471=file471,audio_max_seconds471=audio_seconds471,audio_requested_device474=device453)
    if mixed450:result.update(mixed_image_contract450=True,mixed_image_backend450=backend,mixed_image_selected450=bool(selected450),mixed_edge451=edge451,mixed_save_ids452=save_ids452,mixed_requested_device453=device453)
    if req['op']=='custom_plan':
        result['status']='structure and wheel hashes verified; code not imported; execution compatibility unknown'
        return result
    if req.get('approved') is not True: raise ValueError('explicit trusted code approval required')
    if module in sys.modules or module in getattr(sys,'stdlib_module_names',()): raise ValueError('module name collision')
    old_path=sys.path[:]; old_modules=set(sys.modules)
    try:
        # Add only for this job; this does NOT isolate untrusted Python code.
        sys.path[:0]=wheels; importlib.invalidate_caches()
        spec=zipimport.zipimporter(origins[0]).find_spec(module)
        if not spec or not spec.loader: raise ValueError('custom module missing')
        package=importlib.util.module_from_spec(spec);sys.modules[module]=package;spec.loader.exec_module(package)
        mapping=getattr(package,'NODE_CLASS_MAPPINGS',None)
        if not isinstance(mapping,dict) or not all(t in mapping for t in types): raise ValueError('missing NODE_CLASS_MAPPINGS entries')
        vals={}; outputs=[]
        work451=0; output_pixels452=0; output_bytes452=0
        def charge451(w,h):
            # Cumulative accounting of graph-visible images and argument copies,
            # not a sandbox or a bound on third-party internal allocations.
            nonlocal work451
            if mixed450 and edge451==512:
                work451+=int(w)*int(h)
                if work451>4*1024*1024:raise ValueError('mixed IMAGE work pixel budget exceeded')
        def charge_image451(img):
            charge451(img.shape[2],img.shape[1])
        def scalar(v):
            if type(v) is bool:return v
            if type(v) is int and abs(v)<=2**53:return v
            if type(v) is float and math.isfinite(v):return v
            if type(v) is str and len(v)<=4096:return v
            raise ValueError('only bounded scalar custom values supported')
        def resolve(v):
            if isinstance(v,list):
                node,port=v
                if node not in vals or port>=len(vals[node]):raise ValueError('invalid custom output port')
                return vals[node][port]
            return scalar(v)
        for k in order:
            n=nodes[k];t=n['class_type'];p=n['inputs']
            if t in CUSTOM_STANDARD450:
                m=tensor.m
                if t=='AVSLoadImage':
                    w,h,raw=selected450[k]
                    charge451(w,h)
                    if tensor.name=='numpy':img=m.frombuffer(raw,dtype=m.uint8).astype(m.float32).reshape(1,h,w,3)/255
                    else:img=m.frombuffer(bytearray(raw),dtype=m.uint8).to(dtype=m.float32,device=tensor.device).reshape(1,h,w,3)/255
                elif t=='AVSBlendSolidImages':
                    a,b=tensor.check(resolve(p['a'])),tensor.check(resolve(p['b']))
                    if a.shape!=b.shape:raise ValueError('blend requires equal dimensions')
                    charge_image451(a)
                    weight=p['weight'];rnd=m.rint if tensor.name=='numpy' else m.round
                    img=m.floor((rnd(a*255)*(100-weight)+rnd(b*255)*weight+50)/100)/255
                else:
                    from native_numpy import resize_tensor449
                    src=tensor.check(resolve(p['image']));_,h,w,_=map(int,src.shape)
                    geo=_scale_geometry448(w,h,p,t);_int(geo[0],1,edge451,'result width');_int(geo[1],1,edge451,'result height');charge451(*geo[:2])
                    if geo[-1]=='area' and (geo[0],geo[1])!=(geo[4],geo[5]):charge451(geo[4],geo[5])
                    img=resize_tensor449(tensor,src,geo)
                vals[k]=(tensor.check(img),)
            elif t=='EmptyImage':
                if set(p)!={'width','height','batch_size','color'}:raise ValueError('invalid EmptyImage inputs')
                limit=edge451 if mixed450 else (128 if tensor else 1024)
                w=_int(resolve(p['width']),1,limit,'width');h=_int(resolve(p['height']),1,limit,'height');_int(resolve(p['batch_size']),1,1,'batch_size');c=_int(resolve(p['color']),0,0xffffff,'color');charge451(w,h);vals[k]=((tensor.empty(w,h,c) if tensor else (w,h,c)),)
            elif t in ('ImageInvert','SaveImage'):
                expected={'image'} if t=='ImageInvert' else {'images','filename_prefix'}
                if set(p)!=expected:raise ValueError('invalid image inputs')
                img=resolve(p['image' if t=='ImageInvert' else 'images'])
                if tensor:
                    img=tensor.check(img); _,h,w,_=map(int,img.shape);c=None
                else:
                    if not isinstance(img,tuple) or len(img)!=3:raise ValueError('expected IMAGE')
                    w,h,c=img
                if t=='ImageInvert':
                    charge451(w,h);vals[k]=((tensor.invert(img) if tensor else (w,h,c^0xffffff)),)
                else:
                    prefix=resolve(p['filename_prefix'])
                    if not isinstance(prefix,str) or not 1<=len(prefix)<=80 or not re.fullmatch(r'[\w .-]+',prefix) or prefix in ('.','..'):raise ValueError('unsafe filename_prefix')
                    charge451(w,h)
                    png=_png_pixels(w,h,tensor.pixels(img)) if tensor else _png(w,h,c)
                    encoded=base64.b64encode(png).decode('ascii')
                    if mixed450:
                        output_pixels452+=w*h;output_bytes452+=len(encoded)
                        if output_pixels452>1024*1024 or output_bytes452>4600000:raise ValueError('mixed IMAGE output budget exceeded')
                    outputs.append({'node':k,'width':w,'height':h,'rgb':c,'label':prefix,'png':encoded})
            elif t=='SaveAudio':
                prefix=resolve(p['filename_prefix'])
                if not isinstance(prefix,str) or not 1<=len(prefix)<=80 or not re.fullmatch(r'[\w .-]+',prefix) or prefix in ('.','..'):raise ValueError('unsafe filename_prefix')
                outputs.append(dict(node=k,label=prefix,**(wav_file471(resolve(p['audio']),tensor,audio_path471) if file471 else wav_audio470(resolve(p['audio']),tensor))))
            else:
                cls=mapping[t]; fn=getattr(cls,'FUNCTION',None); returns=getattr(cls,'RETURN_TYPES',None)
                if not isinstance(fn,str) or not re.fullmatch(r'[A-Za-z][A-Za-z0-9_]*',fn) or not isinstance(returns,tuple) or not 1<=len(returns)<=8 or any(x not in (('INT','FLOAT','STRING','BOOLEAN','IMAGE') if tensor else ('INT','FLOAT','STRING','BOOLEAN')) and not (audio470 and (x=='AUDIO' or x in AUDIO_HANDLES472)) for x in returns):raise ValueError('unsupported custom node contract: '+t)
                schema=cls.INPUT_TYPES()
                if not isinstance(schema,dict) or set(schema)-{'required','optional'}:raise ValueError('hidden/dynamic custom inputs unsupported')
                required=schema.get('required',{});optional=schema.get('optional',{})
                if not set(required)<=set(p) or set(p)-set(required)-set(optional):raise ValueError('custom inputs mismatch: '+t)
                def matches(value, kind):
                    if audio470 and kind=='AUDIO':check_audio471(value,tensor);return True
                    if audio470 and kind in AUDIO_HANDLES472:return isinstance(value,AudioHandle472) and value.kind==kind
                    if tensor and kind=='IMAGE': tensor.check(value);return True
                    return (kind=='INT' and type(value) is int) or (kind=='FLOAT' and type(value) in (float,int)) or (kind=='STRING' and type(value) is str) or (kind=='BOOLEAN' and type(value) is bool)
                kwargs={}
                for name,link in p.items():
                    spec=(required|optional)[name];value=resolve(link)
                    if not isinstance(spec,tuple) or not spec:raise ValueError('invalid custom input schema')
                    if isinstance(spec[0],(list,tuple)):
                        choices,_,_=combo473(spec)
                        if type(value) is not str or value not in choices:raise ValueError('custom choice not available: '+name)
                        kwargs[name]=value
                        continue
                    if audio470 and spec[0] in AUDIO_HANDLES472:
                        if not isinstance(link,list) or not matches(value,spec[0]):raise ValueError('typed handle connection required: '+name)
                        kwargs[name]=audio_handle472(spec[0],value.value,tensor).value
                        continue
                    value=check_audio471(value,tensor) if audio470 and spec[0]=='AUDIO' else tensor.check(value) if tensor and spec[0]=='IMAGE' else scalar(value)
                    if audio470 and spec[0]=='AUDIO':value=dict(value,waveform=value['waveform'].clone())
                    if not matches(value,spec[0]):raise ValueError('unsupported or mismatched custom input: '+name)
                    # A mixed graph's shared IMAGE branch must not be mutated by an in-place custom filter.
                    if mixed450 and spec[0]=='IMAGE':
                        charge_image451(value);value=value.copy() if tensor.name=='numpy' else value.clone()
                    kwargs[name]=value
                out=getattr(cls(),fn)(**kwargs)
                if not isinstance(out,tuple) or len(out)!=len(returns):raise ValueError('custom output tuple mismatch')
                vals[k]=tuple(audio_handle472(kind,v,tensor) if audio470 and kind in AUDIO_HANDLES472 else check_audio471(v,tensor) if audio470 and kind=='AUDIO' else tensor.check(v) if tensor and kind=='IMAGE' else scalar(v) for v,kind in zip(out,returns))
                if not all(matches(v,t) for v,t in zip(vals[k],returns)):raise ValueError('custom output type mismatch')
                if mixed450:
                    for value,kind in zip(vals[k],returns):
                        if kind=='IMAGE':charge_image451(value)
        result.update(executed=True,runnable=True,outputs=outputs,status='custom node execution completed; not full ComfyUI')
        if audio470:result.update(audio_executed470=True,audio_device474=device453)
        if tensor:result.update(tensor_backend=tensor.name,comfy_tensor_nodes_verified=True)
        if mixed450:result.update(mixed_image_executed450=True,mixed_image_device450=tensor.device,mixed_work_pixels451=work451,mixed_output_pixels452=output_pixels452)
        return result
    finally:
        sys.path[:]=old_path
        # Drop references to wheel modules; code may have other side effects. Restart app if needed.
        for name in set(sys.modules)-old_modules:
            obj=sys.modules.get(name); filename=str(getattr(obj,'__file__',''))
            if name==module or any(filename.startswith(w+os.sep) for w in wheels):sys.modules.pop(name,None)
        importlib.invalidate_caches()



# A bounded CPU AUDIO contract, not a full ComfyUI model executor.
def audio_graph470(nodes,edges):
    saves=[k for k,n in nodes.items() if n['class_type']=='SaveAudio']
    if not saves:return None
    if len(saves)!=1 or len(nodes)>32:raise ValueError('AUDIO requires one SaveAudio and at most 32 nodes')
    sink=saves[0];p=nodes[sink]['inputs']
    if set(p)!={'audio','filename_prefix'} or not isinstance(p['audio'],list):raise ValueError('invalid SaveAudio inputs')
    if any(sink in v for v in edges.values()):raise ValueError('SaveAudio must be terminal')
    reachable=set()
    def visit(k):
        if k in reachable:return
        reachable.add(k)
        for v in edges[k]:visit(v)
    visit(sink)
    if reachable!=set(nodes):raise ValueError('disconnected AUDIO graph')
    if any(n['class_type'] in SUPPORTED|CUSTOM_STANDARD450 for n in nodes.values()):raise ValueError('mixed IMAGE/AUDIO unsupported')
    return sink

def checked_audio470(value,tensor,max_seconds=15):
    m=tensor.m
    if type(value) is not dict or set(value)!={'waveform','sample_rate'}:raise ValueError('expected AUDIO waveform/sample_rate')
    rate=_int(value['sample_rate'],8000,48000,'sample rate');w=value['waveform']
    device=getattr(tensor,'device','cpu')
    if device not in ('cpu','mps'):raise ValueError('unsupported AUDIO device')
    if not isinstance(w,m.Tensor) or w.device.type!=device or w.dtype!=m.float32 or w.layout!=m.strided or w.ndim!=3 or w.shape[0]!=1 or w.shape[1] not in (1,2) or not 1<=w.shape[2]<=rate*max_seconds:raise ValueError(f'AUDIO requires {device} float32 [1,1..2,frames], at most {max_seconds} seconds')
    for offset in range(0,w.shape[2],65536):
        if not bool(m.isfinite(w[...,offset:offset+65536]).all().item()):raise ValueError('nonfinite AUDIO')
    return {'waveform':w,'sample_rate':rate}

def wav_audio470(value,tensor):
    import array,wave
    audio=checked_audio470(value,tensor);w=audio['waveform'];rate=audio['sample_rate'];channels,frames=map(int,w.shape[1:])
    pcm=array.array('h',(w[0].to('cpu').transpose(0,1).clamp(-1,1)*32767).round().to(tensor.m.int16).flatten().tolist())
    if sys.byteorder!='little':pcm.byteswap()
    out=io.BytesIO()
    with wave.open(out,'wb') as f:
        f.setnchannels(channels);f.setsampwidth(2);f.setframerate(rate);f.writeframes(pcm.tobytes())
    return dict(wav=base64.b64encode(out.getvalue()).decode('ascii'),sample_rate=rate,channels=channels,frames=frames)

def wav_file471(value,tensor,path):
    import array,wave
    audio=checked_audio470(value,tensor,180);w=audio['waveform'];rate=audio['sample_rate'];channels,frames=map(int,w.shape[1:])
    # Exclusive creation, bounded chunk conversion, no massive Python integer list or Base64 result.
    created=False
    try:
        with path.open('xb') as raw:
            created=True
            with wave.open(raw,'wb') as f:
                f.setnchannels(channels);f.setsampwidth(2);f.setframerate(rate);f.setnframes(frames)
                for start in range(0,frames,65536):
                    pcm=array.array('h',(w[0,:,start:start+65536].to('cpu').transpose(0,1).clamp(-1,1)*32767).round().to(tensor.m.int16).flatten().tolist())
                    if sys.byteorder!='little':pcm.byteswap()
                    f.writeframesraw(pcm.tobytes())
        size=path.stat().st_size
        if size!=44+frames*channels*2:raise ValueError('AUDIO WAV size mismatch')
        digest=hashlib.sha256()
        with path.open('rb') as raw:
            for chunk in iter(lambda:raw.read(1024*1024),b''):digest.update(chunk)
        return dict(wav_file471='avs-audio471.wav',wav_size471=size,wav_sha256471=digest.hexdigest(),sample_rate=rate,channels=channels,frames=frames)
    except BaseException:
        if created:path.unlink(missing_ok=True)
        raise


def _cached(p, root):
    path=Path(root)/(p['sha256']+'.whl')
    if not path.is_file() or path.stat().st_size>600000: return False
    return hashlib.sha256(path.read_bytes()).hexdigest()==p['sha256']


# E11f: single-output typed mixed-backend API graph. No inline code or model
# paths in the plan. External wheel code requires a separate host approval.
def mixed_plan(graph):
    nodes, _, order = _graph(graph)
    if len(nodes) > 16: raise ValueError('mixed graph: maximum 16 nodes')
    types = {}; steps = []; python_nodes = {}; python_tail = None
    used = set(); sinks = []
    def link(p, key, expected):
        v = p[key]
        if not isinstance(v, list) or len(v) != 2 or v[1] != 0 or types.get(v[0]) != expected:
            raise ValueError('expected '+expected+' output 0 for '+key)
        if v[0] in used: raise ValueError('mixed graph does not support branching')
        used.add(v[0]); return v[0]
    def exact(p, keys):
        if set(p) != set(keys): raise ValueError('unexpected or missing inputs')
    def flush_python():
        nonlocal python_tail
        if python_tail is not None:
            g = dict(python_nodes)
            # _graph allows only safe node IDs. Choose a fresh terminal ID.
            k = 'avs_mixed_export'
            while k in g: k += '_'
            g[k] = dict(class_type='SaveImage', inputs=dict(images=[python_tail,0],filename_prefix='AVS mixed intermediate'))
            plan = _api_plan(g)
            if not plan['runnable']: raise ValueError('Python subgraph blocked: '+str(plan['blocked']))
            steps.append(dict(kind='python_image',workflow=g)); python_nodes.clear(); python_tail=None
    for k in order:
        t = nodes[k]['class_type']; p = nodes[k]['inputs']
        if t == 'EmptyImage':
            if python_tail is not None: raise ValueError('only one Python image chain')
            exact(p, ('width','height','batch_size','color'))
            _int(p['width'],1,1024,'width'); _int(p['height'],1,1024,'height'); _int(p['batch_size'],1,1,'batch_size'); _int(p['color'],0,0xffffff,'color')
            python_nodes[k]=nodes[k]; python_tail=k; types[k]='IMAGE'
        elif t == 'ImageInvert':
            exact(p, ('image',)); source=link(p,'image','IMAGE')
            if source != python_tail: raise ValueError('ImageInvert supports only the Python EmptyImage chain in e11f')
            python_nodes[k]=nodes[k]; python_tail=k; types[k]='IMAGE'
        elif t == 'AVSPromptText':
            exact(p, ('text',)); text=p['text']
            if not isinstance(text,str) or not text.strip() or len(text)>4000 or '\x00' in text: raise ValueError('invalid prompt text')
            steps.append(dict(kind='python_text',text=text)); types[k]='STRING'
        elif t in ('AVSPythonCustomImage','AVSNumPyCustomImage','AVSDesktopTensorCustomImage'):
            native = t == 'AVSNumPyCustomImage'; desktop = t == 'AVSDesktopTensorCustomImage'
            exact(p, ('workflow_json','lock_json','module','numpy_filename','numpy_sha256') if native else ('workflow_json','lock_json','module','backend','backend_version') if desktop else ('workflow_json','lock_json','module'))
            import json
            def unique(pairs):
                d={}
                for key,val in pairs:
                    if key in d: raise ValueError('duplicate nested JSON key')
                    d[key]=val
                return d
            if not isinstance(p['module'],str) or not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]{0,79}',p['module']): raise ValueError('invalid custom module')
            for key in ('workflow_json','lock_json'):
                if not isinstance(p[key],str) or len(p[key].encode('utf-8'))>24000: raise ValueError('nested JSON size limit')
            custom=json.loads(p['workflow_json'],object_pairs_hook=unique)
            lock=json.loads(p['lock_json'],object_pairs_hook=unique)
            sub,_,_= _graph(custom)
            if len(sub)>16 or sum(n['class_type']=='SaveImage' for n in sub.values())!=1: raise ValueError('custom segment requires one SaveImage, maximum 16 nodes')
            if not isinstance(lock,dict): raise ValueError('invalid custom lock')
            step=dict(kind='python_tensor_image' if native else 'python_custom_image',workflow=custom,lock=lock,module=p['module'])
            if desktop:
                from _avs_packaging_e11c.version import Version
                if p['backend'] not in ('numpy','torch') or not isinstance(p['backend_version'],str) or len(p['backend_version'])>80:raise ValueError('invalid desktop tensor backend/version')
                step.update(backend=p['backend'],backend_version=str(Version(p['backend_version'])))
            if native:
                from _avs_packaging_e11c.utils import parse_wheel_filename
                filename=p['numpy_filename']; sha=p['numpy_sha256']
                if not isinstance(filename,str) or not re.fullmatch(r'numpy-[A-Za-z0-9_.+!-]{1,160}\.whl',filename) or not isinstance(sha,str) or not re.fullmatch(r'[a-fA-F0-9]{64}',sha): raise ValueError('invalid NumPy wheel identity')
                name,version,_,tags=parse_wheel_filename(filename)
                if name!='numpy' or not any(t.interpreter=='cp314' and t.abi=='cp314' and re.fullmatch(r'android_\d+_arm64_v8a',t.platform) for t in tags): raise ValueError('Android CPython 3.14 NumPy wheel required')
                step.update(numpy_filename=filename,numpy_sha256=sha.lower(),numpy_version=str(version))
            steps.append(step); types[k]='IMAGE' 
        elif t == 'AVSLoadImage':
            exact(p, ()); steps.append(dict(kind='load_image')); types[k]='IMAGE'
        elif t in ('AVSGenerateImage','AVSGenerateVideo'):
            exact(p, ('prompt',)); link(p,'prompt','STRING')
            kind='cpp_image' if t=='AVSGenerateImage' else 'cpp_video'
            steps.append(dict(kind=kind)); types[k]='IMAGE' if kind=='cpp_image' else 'VIDEO'
        elif t in ('AVSTripoSR','AVSDepthAI'):
            exact(p, ('image',)); source=link(p,'image','IMAGE')
            if source == python_tail: flush_python()
            steps.append(dict(kind='onnx_tripo' if t=='AVSTripoSR' else 'onnx_depth')); types[k]='MESH'
        elif t in ('SaveImage','AVSSaveVideo','AVSSaveMesh'):
            key, typ = {'SaveImage':('images','IMAGE'),'AVSSaveVideo':('video','VIDEO'),'AVSSaveMesh':('mesh','MESH')}[t]
            exact(p,(key,'filename_prefix')); source=link(p,key,typ)
            if source == python_tail: flush_python()
            label=p['filename_prefix']
            if not isinstance(label,str) or not 1<=len(label)<=80 or not re.fullmatch(r'[\w .-]+',label) or label in ('.','..'): raise ValueError('unsafe filename_prefix')
            sinks.append((k,typ,label)); types[k]='SINK'
        else: raise ValueError('unsupported mixed node: '+t)
    if len(sinks)!=1 or len(used)!=len(nodes)-1 or python_tail is not None or order[-1]!=sinks[0][0]:
        raise ValueError('mixed graph requires one connected linear chain and one terminal save')
    # No asset or arbitrary model path is returned. Steps execute sequentially.
    return dict(ok=True,executed=False,kind='mixed',steps=steps,output=sinks[0][1],label=sinks[0][2],order=order)


def mixed_text(text):
    if not isinstance(text,str) or not text.strip() or len(text)>4000 or '\x00' in text: raise ValueError('invalid prompt text')
    return dict(ok=True,executed=True,text=text.replace('\r\n','\n').replace('\r','\n').strip())


# E11f3: bounded DAG. Preserve the original single-chain planner as a
# compatibility API and reuse its validation for isolated leaf stages.
def mixed_dag_plan(graph):
    nodes, edges, _ = _graph(graph)
    if len(nodes)>16: raise ValueError('mixed DAG maximum 16 nodes')
    # Canonical DFS: independent of JSON object insertion order.
    _, _, order = _graph({k:dict(n,inputs=dict(sorted(n['inputs'].items()))) for k,n in sorted(nodes.items())})
    types={}; solid={}; texts={}; steps=[]; sinks=[]
    def exact(p, keys):
        if set(p)!=set(keys): raise ValueError('unexpected or missing inputs')
    def link(p,key,typ):
        v=p[key]
        if not isinstance(v,list) or len(v)!=2 or type(v[1]) is not int or v[1]!=0 or types.get(v[0])!=typ:
            raise ValueError('expected '+typ+' output 0 for '+key)
        return v[0]
    def leaf(k,typ):
        save={'STRING':None,'IMAGE':'SaveImage'}[typ]
        if typ=='STRING':
            p=nodes[k]['inputs'];exact(p,('text',));text=p['text'];mixed_text(text)
            return dict(kind='python_text',text=text)
        # Synthetic IDs isolate original IDs from generated sink names.
        return mixed_plan({'source':nodes[k], 'sink':dict(class_type=save,inputs=dict(images=['source',0],filename_prefix='AVS'))})['steps'][0]
    for k in order:
        t=nodes[k]['class_type'];p=nodes[k]['inputs'];refs=[]
        if t=='AVSPromptText':
            step=leaf(k,'STRING');typ='STRING';texts[k]=mixed_text(step['text'])['text']
        elif t in ('EmptyImage','AVSPythonCustomImage','AVSNumPyCustomImage','AVSDesktopTensorCustomImage','AVSLoadImage'):
            step=leaf(k,'IMAGE');typ='IMAGE'
            if t=='EmptyImage':solid[k]=(p['width'],p['height'])
        elif t=='ImageInvert':
            exact(p,('image',));refs=[link(p,'image','IMAGE')]
            if refs[0] not in solid:raise ValueError('ImageInvert requires built-in solid IMAGE')
            solid[k]=solid[refs[0]];step=dict(kind='python_invert');typ='IMAGE'
        elif t=='AVSBlendSolidImages':
            exact(p,('a','b','weight'));refs=[link(p,'a','IMAGE'),link(p,'b','IMAGE')]
            if refs[0] not in solid or refs[1] not in solid or solid[refs[0]]!=solid[refs[1]]:raise ValueError('blend requires equally sized built-in solid IMAGEs')
            weight=_int(p['weight'],0,100,'blend weight');solid[k]=solid[refs[0]];step=dict(kind='python_blend',weight=weight);typ='IMAGE'
        elif t=='AVSJoinPrompt':
            exact(p,('a','b'));refs=[link(p,'a','STRING'),link(p,'b','STRING')];step=dict(kind='python_join');typ='STRING';texts[k]=mixed_text(', '.join(texts[v] for v in refs))['text']
        elif t in ('AVSGenerateImage','AVSGenerateVideo'):
            exact(p,('prompt',));refs=[link(p,'prompt','STRING')];step=dict(kind='cpp_image' if t=='AVSGenerateImage' else 'cpp_video');typ='IMAGE' if t=='AVSGenerateImage' else 'VIDEO'
        elif t in ('AVSTripoSR','AVSDepthAI'):
            exact(p,('image',));refs=[link(p,'image','IMAGE')];step=dict(kind='onnx_tripo' if t=='AVSTripoSR' else 'onnx_depth');typ='MESH'
        elif t in ('SaveImage','AVSSaveVideo','AVSSaveMesh'):
            key,typ={'SaveImage':('images','IMAGE'),'AVSSaveVideo':('video','VIDEO'),'AVSSaveMesh':('mesh','MESH')}[t]
            exact(p,(key,'filename_prefix'));source=link(p,key,typ);label=p['filename_prefix']
            if not isinstance(label,str) or not 1<=len(label)<=80 or not re.fullmatch(r'[\w .-]+',label) or label in ('.','..'):raise ValueError('unsafe filename_prefix')
            sinks.append(dict(id=k,source=source,kind=typ,label=label));types[k]='SINK';continue
        else:raise ValueError('unsupported mixed DAG node: '+t)
        types[k]=typ;steps.append(dict(step,id=k,inputs=refs,output=typ))
    if not 1<=len(sinks)<=4 or not 1<=len(steps)<=12:raise ValueError('mixed DAG requires 1..4 saves and 1..12 execution steps')
    reachable=set()
    def mark(k):
        if k in reachable:return
        reachable.add(k)
        for v in edges[k]:mark(v)
    for sink in sinks:mark(sink['id'])
    if reachable!=set(nodes):raise ValueError('unused or disconnected node')
    return dict(ok=True,executed=False,kind='mixed_dag',steps=steps,outputs=sinks,order=order)


def mixed_solid(req):
    # Real worker operation: only bounded, constant RGB images, no arbitrary file paths.
    mode=req.get('mode');w=_int(req.get('width'),1,1024,'width');h=_int(req.get('height'),1,1024,'height');a=_int(req.get('a'),0,0xffffff,'a')
    if mode=='invert':
        if set(req)!={'op','mode','width','height','a'}:raise ValueError('unexpected invert input')
        rgb=a^0xffffff
    elif mode=='blend':
        if set(req)!={'op','mode','width','height','a','b','weight'}:raise ValueError('unexpected blend input')
        b=_int(req.get('b'),0,0xffffff,'b');weight=_int(req.get('weight'),0,100,'weight')
        rgb=sum(((((a>>shift)&255)*(100-weight)+((b>>shift)&255)*weight+50)//100)<<shift for shift in (0,8,16))
    else:raise ValueError('unknown solid operation')
    return dict(ok=True,executed=True,outputs=[dict(width=w,height=h,rgb=rgb,png=base64.b64encode(_png(w,h,rgb)).decode('ascii'))])


# Next298: execute only the data-only solid-image subset of the original
# Avalonia mixed DAG. No custom code, native inference, or user file paths.
def builtin_solid_dag(graph):
    nodes,_,_=_graph(graph)
    if any(n['class_type'] not in ('EmptyImage','ImageInvert','AVSBlendSolidImages','SaveImage') for n in nodes.values()):
        raise ValueError('solid DAG supports only EmptyImage, ImageInvert, AVSBlendSolidImages and SaveImage')
    plan=mixed_dag_plan(graph)
    values={}
    for step in plan['steps']:
        kind=step['kind']; refs=step['inputs']
        if kind=='python_image':
            g=step['workflow']; n,_,order=_graph(g)
            result=_evaluate(n,order,False)[0]
        else:
            x=values[refs[0]]
            req=dict(op='mixed_solid',mode='invert' if kind=='python_invert' else 'blend',width=x['width'],height=x['height'],a=x['rgb'])
            if kind=='python_blend':
                y=values[refs[1]]
                req.update(b=y['rgb'],weight=step['weight'])
            elif kind!='python_invert':raise ValueError('unexpected solid stage')
            result=mixed_solid(req)['outputs'][0]
        values[step['id']]=result
    outputs=[]
    for sink in plan['outputs']:
        x=values[sink['source']];w,h,c=x['width'],x['height'],x['rgb']
        outputs.append(dict(node=sink['id'],width=w,height=h,rgb=c,label=sink['label'],png=base64.b64encode(_png(w,h,c)).decode('ascii')))
    return outputs


def builtin_outputs(graph):
    if _has_resize448(graph):return resize_rgb_graph448(graph,{})
    nodes,_,order=_graph(graph)
    if any(n['class_type']=='AVSBlendSolidImages' for n in nodes.values()):return builtin_solid_dag(graph)
    plan=_api_plan(graph)
    if not plan['runnable']:raise ValueError('unsupported graph: '+str(plan['blocked'])[:1000])
    return _evaluate(nodes,order,True)


# Next306: data-only selected-image DAG. Keep the original Avalonia planner,
# substituting validated image dimensions for its constant-image placeholders.
# No graph-supplied file path, Python code, wheel or network access is permitted.
SELECTED_RGB_PIXEL_BUDGET=1024*1024

def selected_pixel_plan(graph, images, *, limit=1024):
    # Shared preflight for the original RGB and native tensor paths.
    if limit not in (128,256,512,1024):raise ValueError("invalid selected-image bound")
    nodes,_,_=_graph(graph)
    kinds=('AVSLoadImage','EmptyImage','ImageInvert','AVSBlendSolidImages','SaveImage')
    if len(nodes)>16 or any(n['class_type'] not in kinds for n in nodes.values()):
        raise ValueError('pixel DAG supports selected RGB images and built-in image operations only')
    loads={k for k,n in nodes.items() if n['class_type']=='AVSLoadImage'}
    if not 1<=len(loads)<=4 or not isinstance(images,dict) or set(images)!=loads:
        raise ValueError('requires exactly one selected image per AVSLoadImage (1..4)')
    shadow=dict(nodes); supplied={}; input_pixels=0
    for k in loads:
        if nodes[k]['inputs']:raise ValueError('AVSLoadImage must not contain paths or inputs')
        row=images[k]
        if not isinstance(row,dict) or set(row)!={'width','height','rgb_hex'}:raise ValueError('invalid selected image fields')
        w=_int(row['width'],1,limit,'width');h=_int(row['height'],1,limit,'height');raw=row['rgb_hex']
        if not isinstance(raw,str) or len(raw)!=w*h*6 or not re.fullmatch(r'[0-9a-f]+',raw):raise ValueError('invalid selected RGB bytes')
        input_pixels+=w*h
        if input_pixels>SELECTED_RGB_PIXEL_BUDGET:raise ValueError('selected image input pixel budget exceeded')
        supplied[k]=(w,h,bytes.fromhex(raw))
        shadow[k]=dict(class_type='EmptyImage',inputs=dict(width=w,height=h,batch_size=1,color=0))
    for n in shadow.values():
        if n['class_type']=='EmptyImage':
            _int(n['inputs'].get('width'),1,limit,'width');_int(n['inputs'].get('height'),1,limit,'height')
    plan=mixed_dag_plan(shadow)
    # The original planner has validated shape equality and all links.
    # Bound total published pixels, including repeated sinks, before executing.
    shapes={}
    for step in plan['steps']:
        k=step['id'];p=shadow[k]['inputs']
        shapes[k]=(p['width'],p['height']) if step['kind']=='python_image' else shapes[step['inputs'][0]]
    if sum(shapes[s['source']][0]*shapes[s['source']][1] for s in plan['outputs'])>SELECTED_RGB_PIXEL_BUDGET:
        raise ValueError('selected image output pixel budget exceeded')
    return shadow,supplied,plan


def builtin_pixel_dag(graph, images):
    if _has_resize448(graph):return resize_rgb_graph448(graph,images)
    shadow,supplied,plan=selected_pixel_plan(graph,images)
    values={}
    # Count each consumer and sink, releasing intermediate RGB buffers once
    # their last graph consumer finishes. Repeated output references stay live.
    uses={k:0 for k in shadow}
    for step in plan['steps']:
        for ref in step['inputs']:uses[ref]+=1
    for sink in plan['outputs']:uses[sink['source']]+=1
    for step in plan['steps']:
        k=step['id'];kind=step['kind'];refs=step['inputs']
        if k in supplied:values[k]=supplied.pop(k);continue
        if kind=='python_image':
            p=shadow[k]['inputs'];w,h,c=p['width'],p['height'],p['color'];values[k]=(w,h,c.to_bytes(3,'big')*(w*h));continue
        w,h,a=values[refs[0]]
        if kind=='python_invert':pixels=a.translate(bytes(range(255,-1,-1)))
        elif kind=='python_blend':
            bw,bh,b=values[refs[1]]
            if (bw,bh)!=(w,h):raise ValueError('blend requires equal dimensions')
            weight=step['weight']
            # Same integer rounding as Foundation mixed_solid, applied per channel.
            pixels=bytes((x*(100-weight)+y*weight+50)//100 for x,y in zip(a,b))
        else:raise ValueError('unexpected pixel stage')
        values[k]=(w,h,pixels)
        for ref in refs:
            uses[ref]-=1
            if uses[ref]==0:values.pop(ref)
    outputs=[]
    for sink in plan['outputs']:
        w,h,pixels=values[sink['source']]
        outputs.append(dict(node=sink['id'],width=w,height=h,label=sink['label'],png=base64.b64encode(_png_pixels(w,h,pixels)).decode('ascii')))
        uses[sink['source']]-=1
        if uses[sink['source']]==0:values.pop(sink['source'])
    return outputs


def pixel_dag_probe():
    graph={'a':dict(class_type='AVSLoadImage',inputs={}),
           'b':dict(class_type='ImageInvert',inputs={'image':['a',0]}),
           's':dict(class_type='SaveImage',inputs={'images':['b',0],'filename_prefix':'probe'})}
    images={'a':dict(width=2,height=1,rgb_hex='0000ffff8000')}
    request=dict(op='pixel_graph',workflow=graph,images=images)
    return request,base64.b64encode(_png_pixels(2,1,bytes.fromhex('ffff00007fff'))).decode('ascii')


import math
# Next448: ComfyUI API-compatible resize subset for the bounded RGB worker.
# Float tensor/custom execution stays separate; this path never imports user code.
RESIZE448={'ImageScale','ImageScaleBy'}
def _has_resize448(graph):
    return isinstance(graph,dict) and any(isinstance(n,dict) and n.get('class_type') in RESIZE448 for n in graph.values() if isinstance(n,dict) and isinstance(n.get('class_type'),str))

def _scale_geometry448(w,h,p,kind):
    method=p['upscale_method']
    if method not in ('nearest-exact','bilinear','area'):raise ValueError('unsupported RGB resize method')
    if kind=='ImageScale':
        nw=_int(p['width'],0,1024,'width');nh=_int(p['height'],0,1024,'height');crop=p['crop']
        if crop not in ('disabled','center'):raise ValueError('invalid crop mode')
        if nw==nh==0:nw,nh=w,h
        elif nw==0:nw=max(1,round(w*nh/h))
        elif nh==0:nh=max(1,round(h*nw/w))
    else:
        scale=p['scale_by']
        if type(scale) not in (int,float) or not math.isfinite(scale) or not .01<=scale<=8:raise ValueError('invalid scale_by')
        nw,nh=round(w*scale),round(h*scale);crop='disabled'
    _int(nw,1,1024,'result width');_int(nh,1,1024,'result height')
    # Center cropping matches Comfy's symmetric crop (both edges rounded).
    x=y=0
    if crop=='center':
        if w*nh>nw*h:x=round((w-h*nw/nh)/2)
        elif w*nh<nw*h:y=round((h-w*nh/nw)/2)
    cw,ch=w-2*x,h-2*y
    if cw<1 or ch<1:raise ValueError('empty center crop')
    return nw,nh,x,y,cw,ch,method

def _resize448(w,h,rgb,geometry):
    nw,nh,x,y,cw,ch,method=geometry
    if (nw,nh,cw,ch)==(w,h,w,h):return rgb
    if method=='nearest-exact':
        xs=[x+((2*i+1)*cw)//(2*nw) for i in range(nw)]
        ys=[y+((2*j+1)*ch)//(2*nh) for j in range(nh)]
        return b''.join(rgb[(sy*w+sx)*3:(sy*w+sx)*3+3] for sy in ys for sx in xs)
    if method=='area':
        from array import array
        stride=cw+1;sums=array('I',[0])*(stride*(ch+1));out=bytearray(nw*nh*3)
        xs=[(i*cw//nw,((i+1)*cw+nw-1)//nw) for i in range(nw)]
        ys=[(j*ch//nh,((j+1)*ch+nh-1)//nh) for j in range(nh)]
        for k in range(3):
            for j in range(1,ch+1):
                row=0;base=((y+j-1)*w+x)*3+k
                for i in range(1,cw+1):
                    row+=rgb[base+(i-1)*3]
                    sums[j*stride+i]=row+sums[(j-1)*stride+i]
            for j,(y0,y1) in enumerate(ys):
                for i,(x0,x1) in enumerate(xs):
                    n=(x1-x0)*(y1-y0)
                    num=sums[y1*stride+x1]-sums[y0*stride+x1]-sums[y1*stride+x0]+sums[y0*stride+x0]
                    out[(j*nw+i)*3+k]=(num+n//2)//n
        return bytes(out)
    # align_corners=False, edge replication, integer RGB round-to-nearest.
    def weights(src,dst,offset):
        d=2*dst
        for i in range(dst):
            z=max(0,min((src-1)*d,(2*i+1)*src-dst));a,f=divmod(z,d)
            yield offset+a,offset+min(a+1,src-1),d-f,f
    xs=list(weights(cw,nw,x));ys=list(weights(ch,nh,y));den=4*nw*nh
    result=bytearray(nw*nh*3);pos=0
    for ya,yb,wa,wb in ys:
        for xa,xb,wx,wy in xs:
            a=(ya*w+xa)*3;b=(ya*w+xb)*3;c=(yb*w+xa)*3;d=(yb*w+xb)*3
            for i in range(3):
                result[pos]=((rgb[a+i]*wx+rgb[b+i]*wy)*wa+(rgb[c+i]*wx+rgb[d+i]*wy)*wb+den//2)//den;pos+=1
    return bytes(result)

def resize_plan449(graph,images,*,limit=1024):
    if limit not in (128,1024):raise ValueError("invalid resize bound")
    # Preflight the complete graph before allocating any generated image.
    nodes,edges,order=_graph(graph)
    allowed=RESIZE448|{'AVSLoadImage','EmptyImage','ImageInvert','AVSBlendSolidImages','SaveImage'}
    if len(nodes)>16 or any(n['class_type'] not in allowed for n in nodes.values()):raise ValueError('resize RGB graph supports built-in image nodes only (16 nodes)')
    loads={k for k,n in nodes.items() if n['class_type']=='AVSLoadImage'}
    if not isinstance(images,dict) or set(images)!=loads or len(loads)>4:raise ValueError('selected image mapping mismatch')
    shapes={};params={};sinks=[];input_pixels=0;work_pixels=0;source_pixels=0
    def exact(p,keys):
        if set(p)!=set(keys.split()):raise ValueError('unexpected or missing input fields')
    def link(p,key):
        v=p[key]
        if not isinstance(v,list) or len(v)!=2 or type(v[1]) is not int or v[1]!=0 or v[0] not in shapes:raise ValueError('expected IMAGE output 0')
        return v[0]
    for k in order:
        t=nodes[k]['class_type'];p=nodes[k]['inputs']
        if t=='AVSLoadImage':
            exact(p,'');row=images[k]
            if not isinstance(row,dict):raise ValueError('invalid selected image')
            exact(row,'width height rgb_hex');w=_int(row['width'],1,limit,'width');h=_int(row['height'],1,limit,'height');raw=row['rgb_hex']
            if not isinstance(raw,str) or len(raw)!=6*w*h or not re.fullmatch('[0-9a-f]+',raw):raise ValueError('invalid selected RGB bytes')
            input_pixels+=w*h
            if input_pixels>SELECTED_RGB_PIXEL_BUDGET:raise ValueError('input pixel budget')
            params[k]=raw
        elif t=='EmptyImage':
            exact(p,'width height batch_size color');w=_int(p['width'],1,limit,'width');h=_int(p['height'],1,limit,'height');_int(p['batch_size'],1,1,'batch size');params[k]=_int(p['color'],0,0xffffff,'color')
        elif t=='ImageInvert':
            exact(p,'image');a=link(p,'image');w,h=shapes[a];params[k]=a
        elif t=='AVSBlendSolidImages':
            exact(p,'a b weight');a,b=link(p,'a'),link(p,'b');w,h=shapes[a]
            if shapes[b]!=(w,h):raise ValueError('blend requires equal dimensions')
            params[k]=(a,b,_int(p['weight'],0,100,'weight'))
        elif t in RESIZE448:
            exact(p,'image upscale_method width height crop' if t=='ImageScale' else 'image upscale_method scale_by');a=link(p,'image');geo=_scale_geometry448(*shapes[a],p,t);w,h=geo[:2];params[k]=(a,geo)
            if geo[-1]=='area' and (w,h,geo[4],geo[5])!=(*shapes[a],*shapes[a]):work_pixels+=geo[4]*geo[5]
        else:
            exact(p,'images filename_prefix');a=link(p,'images');label=p['filename_prefix']
            if not isinstance(label,str) or not 1<=len(label)<=80 or not re.fullmatch(r'[\w .-]+',label) or label in ('.','..'):raise ValueError('unsafe filename_prefix')
            sinks.append((k,a,label));continue
        _int(w,1,limit,"result width");_int(h,1,limit,"result height")
        if t in ("AVSLoadImage","EmptyImage"):
            source_pixels+=w*h
            if source_pixels>SELECTED_RGB_PIXEL_BUDGET:raise ValueError("source pixel budget exceeded")
        shapes[k]=(w,h);work_pixels+=w*h
    if not 1<=len(sinks)<=4 or len(shapes)>12:raise ValueError('requires 1..4 saves and 1..12 execution nodes')
    if work_pixels>12*SELECTED_RGB_PIXEL_BUDGET or sum(math.prod(shapes[a]) for _,a,_ in sinks)>SELECTED_RGB_PIXEL_BUDGET:raise ValueError('pixel budget exceeded')
    reached=set()
    def mark(k):
        if k in reached:return
        reached.add(k)
        for v in edges[k]:mark(v)
    for k,_,_ in sinks:mark(k)
    if reached!=set(nodes):raise ValueError('unused or disconnected node')
    return nodes,edges,order,shapes,params,sinks

def resize_rgb_graph448(graph,images):
    nodes,edges,order,shapes,params,sinks=resize_plan449(graph,images)
    uses={k:0 for k in shapes}
    for refs in edges.values():
        for a in refs:uses[a]+=1
    values={};outputs=[];sinkmap={k:(a,label) for k,a,label in sinks}
    for k in order:
        t=nodes[k]['class_type']
        if t=='SaveImage':
            a,label=sinkmap[k];w,h=shapes[a];outputs.append(dict(node=k,width=w,height=h,label=label,png=base64.b64encode(_png_pixels(w,h,values[a])).decode('ascii')))
        else:
            w,h=shapes[k];p=params[k]
            if t=='AVSLoadImage':pixels=bytes.fromhex(p)
            elif t=='EmptyImage':pixels=p.to_bytes(3,'big')*(w*h)
            elif t=='ImageInvert':pixels=values[p].translate(bytes(range(255,-1,-1)))
            elif t=='AVSBlendSolidImages':
                a,b,weight=p;pixels=bytes((u*(100-weight)+v*weight+50)//100 for u,v in zip(values[a],values[b]))
            else:
                a,geo=p;pixels=_resize448(*shapes[a],values[a],geo)
            values[k]=pixels
        for a in edges[k]:
            uses[a]-=1
            if uses[a]==0:values.pop(a)
    return outputs


# Next450: bounded mixed standard/custom IMAGE graph. The plan validates the
# built-in surface without importing the approved custom wheel. Runtime validates
# actual custom output shapes and every edge; third-party Python is not sandboxed.
CUSTOM_STANDARD450=RESIZE448|{'AVSLoadImage','AVSBlendSolidImages'}
def custom_image_plan450(nodes,edges,images,*,limit=128):
    if type(limit) is not int or limit not in (128,512):raise ValueError('invalid mixed IMAGE edge')
    if len(nodes)>16:raise ValueError('mixed graph supports up to 16 nodes')
    loads={k for k,n in nodes.items() if n['class_type']=='AVSLoadImage'}
    if not isinstance(images,dict) or set(images)!=loads or len(loads)>4:raise ValueError('mixed selected image mapping mismatch')
    sinks=[k for k,n in nodes.items() if n['class_type']=='SaveImage']
    if not 1<=len(sinks)<=4:raise ValueError('mixed graph requires 1..4 SaveImage outputs')
    seen=set()
    def mark(k):
        if k in seen:return
        seen.add(k)
        for v in edges[k]:mark(v)
    for sink in sinks:mark(sink)
    if seen!=set(nodes):raise ValueError('unused or disconnected mixed node')
    if any(v in sinks for links in edges.values() for v in links):raise ValueError('SaveImage is a terminal node')
    selected={}
    def exact(p,keys):
        if set(p)!=set(keys.split()):raise ValueError('unexpected or missing mixed input fields')
    def link(p,key):
        v=p[key]
        if not isinstance(v,list):raise ValueError('mixed IMAGE input requires a link')
        source=nodes[v[0]]['class_type']
        if source=='SaveImage' or (source in SUPPORTED|CUSTOM_STANDARD450 and v[1]!=0):raise ValueError('invalid standard IMAGE output port')
    for k,n in nodes.items():
        t=n['class_type'];p=n['inputs']
        if t=='AVSLoadImage':
            exact(p,'');row=images[k]
            if not isinstance(row,dict):raise ValueError('invalid selected image')
            exact(row,'width height rgb_hex');w=_int(row['width'],1,limit,'width');h=_int(row['height'],1,limit,'height');raw=row['rgb_hex']
            if not isinstance(raw,str) or len(raw)!=6*w*h or not re.fullmatch('[0-9a-f]+',raw):raise ValueError('invalid selected RGB bytes')
            selected[k]=(w,h,bytes.fromhex(raw))
        elif t in RESIZE448:
            exact(p,'image upscale_method width height crop' if t=='ImageScale' else 'image upscale_method scale_by');link(p,'image')
            if p['upscale_method'] not in ('nearest-exact','bilinear','area'):raise ValueError('unsupported mixed resize method')
            if t=='ImageScale':
                _int(p['width'],0,limit,'width');_int(p['height'],0,limit,'height')
                if p['crop'] not in ('disabled','center'):raise ValueError('invalid crop mode')
            elif type(p['scale_by']) not in (int,float) or not math.isfinite(p['scale_by']) or not .01<=p['scale_by']<=8:raise ValueError('invalid scale_by')
        elif t=='AVSBlendSolidImages':
            exact(p,'a b weight');link(p,'a');link(p,'b');_int(p['weight'],0,100,'weight')
        elif t=='ImageInvert':exact(p,'image');link(p,'image')
        elif t=='SaveImage':exact(p,'images filename_prefix');link(p,'images')
        elif t=='EmptyImage':
            exact(p,'width height batch_size color')
            for key,lo,hi in [('width',1,limit),('height',1,limit),('batch_size',1,1),('color',0,0xffffff)]:
                if not isinstance(p[key],list):_int(p[key],lo,hi,key)
    return selected

# Job-local handles for approved AUDIO custom graphs only. Not ComfyUI's model manager.
AUDIO_HANDLES472=frozenset(('MODEL','CLIP','VAE','CONDITIONING','LATENT'))
class AudioHandle472:
    __slots__=('kind','value')
    def __init__(self,kind,value):self.kind,self.value=kind,value

def audio_handle472(kind,value,tensor):
    if value is None or type(value) in (bool,int,float,str,bytes,bytearray):raise ValueError('invalid '+kind+' handle')
    if kind=='LATENT':
        if not isinstance(value,dict) or 'samples' not in value:raise ValueError('LATENT requires samples')
        samples=value['samples'];m=tensor.m
        if not isinstance(samples,m.Tensor) or samples.device.type!=getattr(tensor,'device','cpu') or samples.layout!=m.strided or not samples.is_floating_point() or samples.ndim<2 or samples.numel()==0:raise ValueError('invalid LATENT samples or device')
    if kind=='CONDITIONING' and not isinstance(value,(list,tuple)):raise ValueError('invalid CONDITIONING handle')
    return AudioHandle472(kind,value)



# V1 Comfy INPUT_TYPES choices are literal string lists, not graph links.
def combo473(spec):
    if not isinstance(spec,tuple) or not 1<=len(spec)<=2 or not isinstance(spec[0],(list,tuple)):raise ValueError('invalid choice schema')
    choices=spec[0];opts=spec[1] if len(spec)==2 else {}
    if not isinstance(opts,dict) or not 1<=len(choices)<=128 or any(type(v) is not str or not 1<=len(v)<=256 or any(ord(c)<32 for c in v) for v in choices) or len(set(choices))!=len(choices):raise ValueError('invalid or oversized choice list')
    default=opts.get('default',choices[0])
    if type(default) is not str or default not in choices:raise ValueError('invalid choice default')
    return list(choices),default,opts
