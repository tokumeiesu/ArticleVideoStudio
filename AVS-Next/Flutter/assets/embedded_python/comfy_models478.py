"""ComfyUI template model metadata and streaming acquisition (no model execution)."""
import hashlib,json,os,re,ssl,tempfile,urllib.parse,urllib.request
from pathlib import Path

# Only known public model distribution services; redirects are checked again.
HOSTS={'huggingface.co','hf.co','github.com','raw.githubusercontent.com','civitai.com','www.civitai.com','download.pytorch.org','models.civitai.com','release-assets.githubusercontent.com','objects.githubusercontent.com'}
SUFFIXES=('.huggingface.co','.hf.co','.xethub.hf.co','.civitai.com')

def url_ok(url):
    if not isinstance(url,str) or len(url)>8192 or any(ord(c)<33 for c in url):raise ValueError('invalid model URL')
    u=urllib.parse.urlsplit(url);host=u.hostname or ''
    if u.scheme!='https' or u.username or u.password or u.port not in (None,443) or u.fragment or not (host in HOSTS or any(host.endswith(s) for s in SUFFIXES)):
        raise ValueError('unsupported model download host: '+host)
    return url

def segments(value):
    if not isinstance(value,str) or not value or len(value)>512:raise ValueError('invalid model path')
    parts=value.split('/')
    for p in parts:
        if not p or p in ('.','..') or p[-1] in ' .' or any(c in '\\:<>"|?*' or ord(c)<32 for c in p) or re.fullmatch(r'(?i:CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])',p.split('.')[0]):raise ValueError('unsafe model path')
    return parts

def normalize(item):
    if not isinstance(item,dict):raise ValueError('invalid model declaration')
    directory='/'.join(segments(item.get('directory')));name='/'.join(segments(item.get('name')))
    if directory.casefold().startswith('models/'):directory=directory[7:]
    if directory.casefold()=='models':raise ValueError('model category required')
    url=item.get('url') or None
    if url is not None:url_ok(url)
    sha=item.get('sha256');size=item.get('size')
    if sha is not None and (not isinstance(sha,str) or not re.fullmatch('[a-fA-F0-9]{64}',sha)):raise ValueError('invalid model SHA-256')
    if size is not None and (type(size) is not int or size<=0):raise ValueError('invalid model size')
    return dict(directory=directory,name=name,url=url,sha256=sha.lower() if sha else None,size=size)

def declarations(workflow):
    if not isinstance(workflow,dict):raise ValueError('workflow JSON object required')
    arrays=[]
    def collect(obj):
        if not isinstance(obj,dict):return
        if 'models' in obj:
            if not isinstance(obj['models'],list):raise ValueError('invalid models metadata')
            arrays.append(obj['models'])
    collect(workflow)
    nodes=workflow.get('nodes',[])
    if not isinstance(nodes,list):raise ValueError('invalid workflow nodes')
    for node in nodes:
        if isinstance(node,dict):collect(node.get('properties'))
    items={}
    for array in arrays:
        for raw in array:
            item=normalize(raw);key=(item['directory']+'/'+item['name']).casefold()
            if key in items and items[key]!=item:raise ValueError('conflicting model declarations: '+key)
            items[key]=item
    return list(items.values())

def path_for(root,item):
    parts=segments(item['directory'])+segments(item['name']);p=root
    for part in parts:
        if p.is_symlink() or (hasattr(p,'is_junction') and p.is_junction()):raise ValueError('linked model directory')
        if p.exists() and not p.is_dir():raise ValueError('invalid model directory')
        p=p/part
    if p.is_symlink() or (hasattr(p,'is_junction') and p.is_junction()) or p.exists() and not p.is_file():raise ValueError('invalid model file')
    return p

def digest(path):
    h=hashlib.sha256()
    with path.open('rb') as f:
        for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
    return h.hexdigest()

def status(root,item):
    p=path_for(root,item)
    if not p.exists():return 'missing' if item['url'] else 'manual'
    if p.stat().st_size<=0 or item['size'] is not None and p.stat().st_size!=item['size'] or item['sha256'] and digest(p)!=item['sha256']:return 'conflict'
    return 'verified' if item['sha256'] else 'present_unverified'

class Redirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        url_ok(newurl);return super().redirect_request(req,fp,code,msg,headers,newurl)

def open_model(url):
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),Redirect(),urllib.request.HTTPSHandler(context=ssl.create_default_context()))
    return opener.open(urllib.request.Request(url_ok(url),headers={'User-Agent':'ArticleVideoStudio/0.1','Accept-Encoding':'identity'}),timeout=60)

def download(root,item,opener=open_model):
    item=normalize(item)
    if status(root,item)!='missing':return dict(item,state=status(root,item))
    p=path_for(root,item);p.parent.mkdir(parents=True,exist_ok=True);p=path_for(root,item)
    # An interrupted download never becomes a model. Remove stale partials for this target.
    prefix='.avs-model-'+hashlib.sha256(p.name.encode()).hexdigest()[:20]+'-'
    for old in p.parent.glob(prefix+'*.part'):
        if old.is_file() and not old.is_symlink():old.unlink()
    fd,tmp=tempfile.mkstemp(dir=p.parent,prefix=prefix,suffix='.part');tmp=Path(tmp)
    try:
        h=hashlib.sha256();count=0
        with os.fdopen(fd,'wb') as f,opener(item['url']) as r:
            if r.status!=200:raise ValueError('model HTTP failure')
            length=r.headers.get('Content-Length');length=int(length) if length is not None else None
            if length is not None and length<=0:raise ValueError('empty model response')
            if item['size'] is not None and length is not None and item['size']!=length:raise ValueError('model length mismatch')
            ctype=r.headers.get('Content-Type','').lower()
            if 'text/html' in ctype or 'application/json' in ctype and not p.name.lower().endswith('.json'):raise ValueError('download returned a web page or API error')
            while True:
                b=r.read(1024*1024)
                if not b:break
                count+=len(b)
                if length is not None and count>length or item['size'] is not None and count>item['size']:raise ValueError('model length mismatch')
                h.update(b);f.write(b)
            f.flush();os.fsync(f.fileno())
        if not count or length is not None and count!=length or item['size'] is not None and count!=item['size']:raise ValueError('model length mismatch')
        actual=h.hexdigest()
        if item['sha256'] is not None and item['sha256']!=actual:raise ValueError('model SHA-256 mismatch')
        if path_for(root,item).exists():raise ValueError('model appeared during download; refusing overwrite')
        os.replace(tmp,p)
        return dict(item,state='verified' if item['sha256'] else 'downloaded_unverified',actual_sha256=actual,actual_size=count)
    finally:tmp.unlink(missing_ok=True)

def dispatch(req,root):
    if any(p.is_symlink() or (hasattr(p,'is_junction') and p.is_junction()) for p in (root,root.parent)):raise ValueError('linked model root')
    op=req['op'];items=declarations(req['workflow'])
    if op=='comfy_models_plan':return dict(ok=True,models=[dict(i,state=status(root,i)) for i in items],executed=False)
    if op=='comfy_models_acquire':
        if req.get('approved') is not True or req.get('models')!=items:raise ValueError('approval must match model metadata')
        return dict(ok=True,models=[download(root,i) for i in items],executed=False)
    raise ValueError('unknown model operation')
