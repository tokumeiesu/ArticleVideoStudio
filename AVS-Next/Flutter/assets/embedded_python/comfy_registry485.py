"""Comfy Registry candidate store. Download/inspect only; no install.py or imports.
The Registry status is a distribution filter, not an execution safety guarantee.
"""
import hashlib, json, os, re, stat, tempfile, shutil, time, unicodedata, zipfile, urllib.parse
from pathlib import Path
if 'prepare' not in globals():
    from comfy_source480 import parts, inventory, digest, read_json, HEX, MAX_ARCHIVE, MAX_ENTRIES, MAX_FILE, MAX_TOTAL
    from dependency_setup import atomic_write
else:
    # Bundled mobile bridge has no desktop dependency_setup module.
    def atomic_write(path,data):
        fd,tmp=tempfile.mkstemp(dir=path.parent,prefix='.node-')
        try:
            with os.fdopen(fd,'wb') as f:f.write(data);f.flush();os.fsync(f.fileno())
            os.replace(tmp,path)
        finally:
            if os.path.exists(tmp):os.unlink(tmp)
from _avs_packaging_e11c.requirements import Requirement
from _avs_packaging_e11c.version import Version

ID=re.compile(r'[A-Za-z0-9][A-Za-z0-9_.-]{0,127}')
VER=re.compile(r'\d{1,9}\.\d{1,9}\.\d{1,9}')
API='https://api.comfy.org'
GIT_SHA=re.compile(r'[0-9a-f]{40}')
GIT_ID=re.compile(r'github-[0-9a-f]{40}')
GIT_OWNER=re.compile(r'[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})')
GIT_REPO=re.compile(r'[A-Za-z0-9_.-]{1,100}')

def github_repo488(value):
    if not isinstance(value,str) or len(value)>256:raise ValueError('invalid GitHub repository')
    if value.startswith('https://github.com/'):value=value[len('https://github.com/'):]
    value=value.removesuffix('/').removesuffix('.git')
    pair=value.split('/')
    if len(pair)!=2 or not GIT_OWNER.fullmatch(pair[0]) or not GIT_REPO.fullmatch(pair[1]) or pair[1] in ('.','..'):raise ValueError('expected GitHub owner/repository')
    return value.lower()

def github_id488(repo):return 'github-'+hashlib.sha256(github_repo488(repo).encode()).hexdigest()[:40]

def git_sha488(value):
    if not isinstance(value,str) or not GIT_SHA.fullmatch(value):raise ValueError('expected full GitHub commit SHA')
    return value

def github_json488(path):
    import io
    buf=io.BytesIO();fetch('https://api.github.com'+path,'api.github.com',4*1024**2,buf)
    return json.loads(buf.getvalue())

def github_plan488(repo,commit=None):
    repo=github_repo488(repo)
    if commit is None:
        info=github_json488('/repos/'+repo)
        if info.get('private') is not False or github_repo488(info['full_name'])!=repo:raise ValueError('repository identity mismatch or not public')
        ref=info['default_branch']
        if not isinstance(ref,str) or not ref or len(ref)>256:raise ValueError('invalid default branch')
    else:ref=git_sha488(commit)
    row=github_json488('/repos/'+repo+'/commits/'+urllib.parse.quote(ref,safe=''))
    sha=git_sha488(row['sha'])
    if commit is not None and sha!=commit:raise ValueError('GitHub commit mismatch')
    return dict(id=github_id488(repo),repo=repo,version=sha,track_default=commit is None,executed=False)


def node_id(value):
    if not isinstance(value,str) or not ID.fullmatch(value):raise ValueError('invalid Registry node ID')
    parts(value)
    return value

def version(value):
    if not isinstance(value,str) or not VER.fullmatch(value):raise ValueError('invalid Registry version')
    return value

def url_ok(url,host):
    u=urllib.parse.urlsplit(url)
    if u.scheme!='https' or u.netloc!=host or u.fragment or (host=='cdn.comfy.org' and u.query):raise ValueError('unapproved Registry URL')
    if host not in ('api.comfy.org','cdn.comfy.org','api.github.com','codeload.github.com'):raise ValueError('unapproved node host')
    if host=='cdn.comfy.org' and not u.path.endswith('/node.zip'):raise ValueError('unapproved Registry archive')
    if host=='codeload.github.com' and (u.query or not re.fullmatch(r'/[A-Za-z0-9-]+/[A-Za-z0-9_.-]+/zip/[0-9a-f]{40}',u.path)):raise ValueError('unapproved GitHub archive')
    return url

def fetch(url,host,limit,out):
    import ssl, urllib.request
    from dependency_setup import NoRedirect
    url_ok(url,host)
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect(),urllib.request.HTTPSHandler(context=ssl.create_default_context()))
    deadline=time.monotonic()+600;total=0
    with opener.open(urllib.request.Request(url,headers={'User-Agent':'ArticleVideoStudio/0.1'}),timeout=30) as r:
        if r.status!=200:raise ValueError('Registry HTTP failure')
        declared=r.headers.get('Content-Length')
        if declared is not None and not 0<=int(declared)<=limit:raise ValueError('Registry response limit')
        while True:
            if time.monotonic()>deadline:raise TimeoutError('Registry download timeout')
            b=r.read(min(1024*1024,limit+1-total))
            if not b:break
            total+=len(b)
            if total>limit:raise ValueError('Registry response limit')
            out.write(b)
        if declared is not None and total!=int(declared):raise ValueError('Registry length mismatch')

def api(path,query=None):
    import io
    buf=io.BytesIO();fetch(API+path+('?' + urllib.parse.urlencode(query) if query else ''),'api.comfy.org',4*1024**2,buf)
    return json.loads(buf.getvalue())

def search(text,page=1):
    if not isinstance(text,str) or len(text)>200 or type(page) is not int or not 1<=page<=10000:raise ValueError('invalid Registry search')
    data=api('/nodes/search',dict(search=text,page=page,limit=20,include_banned='false'))
    rows=data['nodes']
    if not isinstance(rows,list) or len(rows)>20:raise ValueError('invalid Registry page')
    result=[]
    for r in rows:
        if r.get('status') not in (None,'NodeStatusActive'):continue
        n=node_id(r['id']);latest=r.get('latest_version') or {}
        result.append(dict(id=n,name=str(r.get('name') or n)[:200],description=str(r.get('description') or '')[:500],version=str(latest.get('version') or '')[:40]))
    return dict(nodes=result,page=page,total=data.get('total'),executed=False)

def requirements(values):
    if not isinstance(values,list) or len(values)>1024:raise ValueError('invalid node requirements')
    result=[]
    for raw in values:
        if not isinstance(raw,str) or len(raw)>2048:raise ValueError('invalid node requirement')
        line=re.split(r'\s+#',raw,maxsplit=1)[0].strip()
        if not line or line.startswith('#'):continue
        # Preserve unsupported pip directives/URLs for display; solver must refuse them.
        if line not in result:result.append(line)
    return result

def release(n,v=None):
    n=node_id(n);q={'version':version(v)} if v else None
    row=api('/nodes/'+urllib.parse.quote(n,safe='')+'/install',q)
    if row.get('status')!='NodeVersionStatusActive' or row.get('deprecated') is True:raise ValueError('Registry version not active')
    if row.get('node_id') not in (None,n):raise ValueError('Registry node identity mismatch')
    ver=version(row['version'])
    if v and ver!=v:raise ValueError('Registry version mismatch')
    return dict(id=n,version=ver,url=url_ok(row['downloadUrl'],'cdn.comfy.org'),requirements=requirements(row.get('dependencies') or []))

def root_dir(base):
    p=base/'comfy-registry485';p.mkdir(exist_ok=True)
    if p.is_symlink() or not p.is_dir():raise ValueError('invalid Registry store')
    return p

def pack_dir(root,n):
    p=root/('node-'+node_id(n).lower());p.mkdir(exist_ok=True)
    if p.is_symlink() or not p.is_dir():raise ValueError('invalid node store')
    return p

def extract(archive,tree,wrapper=None):
    tree.mkdir();seen={};explicit=set();total=0;wrapper_seen=False
    with zipfile.ZipFile(archive) as z:
        rows=z.infolist()
        if not rows or len(rows)>MAX_ENTRIES:raise ValueError('node ZIP entry count')
        for f in rows:
            if f.orig_filename!=f.filename or '\0' in f.orig_filename:raise ValueError('invalid ZIP name')
            rel=parts(f.filename);mode=stat.S_IFMT(f.external_attr>>16)
            if mode not in (0,stat.S_IFDIR,stat.S_IFREG) or mode==stat.S_IFDIR and not f.is_dir() or mode==stat.S_IFREG and f.is_dir() or f.flag_bits&1 or f.compress_type not in (0,8):raise ValueError('unsupported node ZIP entry')
            if wrapper is not None:
                if rel[0].casefold()!=wrapper.casefold():raise ValueError('GitHub archive wrapper mismatch')
                rel=rel[1:]
                if not rel:
                    if not f.is_dir() or f.file_size or wrapper_seen:raise ValueError('invalid GitHub archive root')
                    wrapper_seen=True;continue
            for i in range(1,len(rel)+1):
                path='/'.join(rel[:i]);key=unicodedata.normalize('NFC',path).casefold();kind='dir' if i<len(rel) or f.is_dir() else 'file'
                if key in seen and seen[key]!=(path,kind):raise ValueError('node ZIP collision')
                seen[key]=(path,kind)
            path='/'.join(rel)
            if path in explicit:raise ValueError('duplicate node ZIP entry')
            explicit.add(path);target=tree.joinpath(*rel)
            if f.is_dir():
                if f.file_size:raise ValueError('directory payload')
                target.mkdir(parents=True,exist_ok=True);continue
            total+=f.file_size
            if f.file_size>MAX_FILE or total>MAX_TOTAL:raise ValueError('node ZIP expansion limit')
            target.parent.mkdir(parents=True,exist_ok=True)
            with z.open(f) as src,target.open('xb') as out:shutil.copyfileobj(src,out,1024*1024)
            if target.stat().st_size!=f.file_size:raise ValueError('node ZIP size mismatch')
    if not (tree/'__init__.py').is_file():raise ValueError('Registry pack requires root __init__.py')
    compile((tree/'__init__.py').read_bytes(),'__init__.py','exec',dont_inherit=True)
    if wrapper is not None and (tree/'.gitmodules').exists():raise ValueError('GitHub submodules require manual installation')
    req=tree/'requirements.txt'
    if req.exists():
        if not req.is_file() or req.stat().st_size>128*1024:raise ValueError('invalid requirements.txt')
        return requirements(req.read_text(encoding='utf-8-sig').splitlines())
    return []

def read_candidate(pack):
    pointer=pack/'candidate.json'
    if not pointer.exists() and not pointer.is_symlink():return None
    row=read_json(pointer,2*1024**2);h=row['sha256'];n=node_id(row['id'])
    if 'github' in row:
        source=row['github'];repo=github_repo488(source['repo'])
        if source['repo']!=repo or n!=github_id488(repo) or type(source['track_default']) is not bool:raise ValueError('invalid GitHub receipt')
        git_sha488(row['version'])
    else:
        if GIT_ID.fullmatch(n):raise ValueError('reserved GitHub candidate ID')
        version(row['version'])
    if 'node-'+n.lower()!=pack.name or not isinstance(h,str) or not HEX.fullmatch(h) or row.get('executed') is not False:raise ValueError('invalid node candidate')
    dest=pack/(row['version']+'-'+h)
    if dest.is_symlink() or not dest.is_dir():raise ValueError('invalid node candidate directory')
    archive=dest/'node.zip'
    if archive.is_symlink() or not archive.is_file() or digest(archive)!=h or inventory(dest/'tree')!=row['files']:raise ValueError('node candidate changed')
    if read_json(dest/'receipt.json',2*1024**2)!=row:raise ValueError('node receipt mismatch')
    return row

def public(row):
    return {k:row[k] for k in ('id','version','sha256','requirements','executed')}|{'files':len(row['files']),'runtime_ready':False}|({'github':row['github']} if 'github' in row else {})

def stage(base,n,v=None,update=False):
    n=node_id(n)
    if GIT_ID.fullmatch(n):raise ValueError('reserved GitHub candidate ID')
    pack=pack_dir(root_dir(base),n);old=read_candidate(pack)
    row=release(n,v)
    if old and row['version']==old['version']:return dict(public(old),reused=True)
    if old and update and Version(row['version'])<=Version(old['version']):return dict(public(old),reused=True)
    return store_candidate488(pack,row,'cdn.comfy.org')

def store_candidate488(pack,row,host,github=None):
    n=row['id']
    tmp=Path(tempfile.mkdtemp(prefix='.candidate-',dir=pack))
    try:
        archive=tmp/'node.zip'
        with archive.open('xb') as out:fetch(row['url'],host,MAX_ARCHIVE,out)
        h=digest(archive);req=extract(archive,tmp/'tree',github['repo'].split('/')[1]+'-'+row['version'] if github else None);files=inventory(tmp/'tree')
        receipt=dict(id=n,version=row['version'],sha256=h,requirements=requirements(row['requirements']+req),files=files,executed=False)
        if github is not None:receipt['github']=github
        data=json.dumps(receipt,ensure_ascii=False,sort_keys=True).encode()
        if len(data)>2*1024**2:raise ValueError('node receipt too large')
        (tmp/'receipt.json').write_bytes(data);dest=pack/(row['version']+'-'+h)
        if dest.exists() or dest.is_symlink():
            if dest.is_symlink() or read_json(dest/'receipt.json',2*1024**2)!=receipt or inventory(dest/'tree')!=files or (dest/'node.zip').is_symlink() or digest(dest/'node.zip')!=h:raise ValueError('node candidate collision')
        else:tmp.rename(dest)
        atomic_write(pack/'candidate.json',data)
        return dict(public(receipt),reused=False)
    finally:
        if tmp.exists():shutil.rmtree(tmp)

def github_stage488(base,repo,commit,track_default=False):
    repo=github_repo488(repo);sha=git_sha488(commit)
    if type(track_default) is not bool:raise ValueError('invalid tracking choice')
    n=github_id488(repo);pack=pack_dir(root_dir(base),n);old=read_candidate(pack)
    source=dict(repo=repo,track_default=track_default)
    if old and old['version']==sha:
        if old.get('github')!=source:raise ValueError('existing GitHub tracking mode differs')
        return dict(public(old),reused=True)
    if old and old.get('github')!=source:raise ValueError('existing GitHub tracking mode differs')
    row=dict(id=n,version=sha,url='https://codeload.github.com/'+repo+'/zip/'+sha,requirements=[])
    return store_candidate488(pack,row,'codeload.github.com',source)

def candidates(base):
    result=[]
    for p in sorted(root_dir(base).iterdir()):
        if p.name in ('combined-dependencies','manager-registry-dependencies525'):
            if manager_link490(p) or not p.is_dir():raise ValueError('invalid Registry dependency store')
            continue
        if p.is_symlink() or not p.is_dir():raise ValueError('invalid Registry entry')
        r=read_candidate(p)
        if r:result.append(public(r))
    return result


def disabled517(base):
    path=base/'comfy-registry-selection517.json'
    if not path.exists() and not path.is_symlink():return []
    row=read_json(path,512*1024)
    if not isinstance(row,dict) or row.get('schema')!=1 or not isinstance(row.get('disabled'),list):raise ValueError('invalid Registry selection')
    ids=row['disabled']
    if any(not isinstance(n,str) or node_id(n)!=n or n!=n.lower() for n in ids) or ids!=sorted(set(ids)):raise ValueError('invalid Registry disabled IDs')
    return ids


def selected517(base):
    disabled=set(disabled517(base))
    return [n for n in candidates(base) if n['id'].lower() not in disabled]


def selection517(base,req=None):
    nodes=candidates(base);disabled=set(disabled517(base))
    if req is not None:
        n=req.get('id');enabled=req.get('enabled')
        if type(enabled) is not bool or not isinstance(n,str):raise ValueError('invalid Registry selection request')
        row=next((x for x in nodes if x['id']==n),None)
        if row is None or req.get('sha256')!=row['sha256'] or req.get('version')!=row['version']:raise ValueError('Registry selection candidate changed')
        if enabled:disabled.discard(n.lower())
        else:disabled.add(n.lower())
        atomic_write(base/'comfy-registry-selection517.json',json.dumps(dict(schema=1,disabled=sorted(disabled)),sort_keys=True).encode())
    return dict(nodes=nodes,disabled517=sorted(disabled),executed=False)

def refresh(base):
    result=[];errors=[]
    for row in candidates(base):
        try:
            if 'github' in row:
                source=row['github']
                if not source['track_default']:result.append(dict(row,reused=True));continue
                plan=github_plan488(source['repo']);result.append(github_stage488(base,source['repo'],plan['version'],True))
            else:result.append(stage(base,row['id'],update=True))
        except Exception as exc:errors.append(dict(id=row['id'],error=str(exc)[:500]))
    return dict(nodes=result,errors=errors,executed=False)

def combined_context(root,base,req):
    import comfy_dependencies484 as official
    candidate,site,fixed,roots,identity=official.context(root,base,req)
    nodes=selected517(base)
    for n in nodes:
        for raw in n['requirements']:
            r=Requirement(raw)
            if r.url:raise ValueError('unsupported node requirement URL: '+raw)
            roots.append(raw)
    roots=list(dict.fromkeys(roots))
    identity=dict(identity,requirements_sha256=official.stable(roots),nodes_sha256=official.stable(nodes))
    return candidate,site,fixed,roots,identity,nodes

def combined_store525(base,req):
    from comfy_dependencies484 import manager_mode489
    from native_torch import PROFILE527
    return root_dir(base)/(('manager-registry-dependencies525' if manager_mode489(req) else 'combined-dependencies')+('-cu128-527' if PROFILE527=='cu128' else ''))

def dependency_plan(root,base,req):
    import comfy_dependencies484 as official
    from torch_extensions475 import auto_plan476
    from dependency_setup import release as pypi_release
    candidate,site,fixed,roots,identity,nodes=combined_context(root,base,req)
    if not nodes:raise ValueError("no enabled Registry candidates")
    resolved=auto_plan476(roots,[],pypi_release,fixed,all_wheels484=True)
    plan=dict(identity=identity,**resolved)
    entries,_=official.checked_lock(plan,identity,fixed)
    if req.get('op')=='comfy_registry_dependencies485':
        store=combined_store525(base,req);store.mkdir(exist_ok=True)
        if store.is_symlink() or not store.is_dir():raise ValueError('invalid combined dependency store')
        pid=official.stable(plan);cache=store/pid;cache.mkdir(exist_ok=True)
        if cache.is_symlink() or not cache.is_dir():raise ValueError('invalid combined wheel cache')
        for item in entries.values():official.ext.acquire(item,cache)
        with tempfile.TemporaryDirectory(prefix='avs-registry-dependency-check-') as tmp:
            official.verify_into(plan,identity,fixed,roots,candidate,site,cache,Path(tmp))
        if combined_context(root,base,req)[4:]!=(identity,nodes):raise ValueError('combined dependency identity changed')
        atomic_write(store/'ready.json',json.dumps(dict(id=pid,plan=plan),sort_keys=True).encode())
        return dict(commit=identity['commit'],nodes=nodes,dependency_id=pid,packages=len(entries),manager_registry525=identity.get('manager489') is True,executed=False,runtime_ready=False)
    return dict(commit=identity['commit'],nodes=nodes,plan=plan,executed=False,runtime_ready=False)

def combined_ready(root,base,req):
    import comfy_dependencies484 as official
    candidate,site,fixed,roots,identity,nodes=combined_context(root,base,req)
    if not nodes:return None
    store=combined_store525(base,req)
    if store.is_symlink():raise ValueError('linked combined dependency store')
    row=official.read_ready(store,identity,fixed)
    if row is None:return None
    cache=store/row['id']
    if cache.is_symlink() or not cache.is_dir():raise ValueError('missing combined wheel cache')
    es,_=official.checked_lock(row['plan'],identity,fixed)
    for item in es.values():
        p=cache/(item['sha256']+'.whl')
        if p.is_symlink() or not p.is_file() or p.stat().st_size!=item['size'] or digest(p)!=item['sha256']:raise ValueError('changed combined wheel: '+item['name'])
    return candidate,site,fixed,roots,identity,nodes,row,cache,len(es)

def combined_status(root,base,req):
    ready=combined_ready(root,base,req)
    if ready is None:return dict(commit=req['commit'],nodes=selected517(base),dependency_id=None,executed=False,runtime_ready=False)
    _,_,_,_,identity,nodes,row,_,count=ready
    return dict(commit=identity['commit'],nodes=nodes,dependency_id=row['id'],packages=count,manager_registry525=identity.get('manager489') is True,executed=False,runtime_ready=False)

def launch_combined(root,base,req,scratch):
    """Only exact user-approved node versions, in a disposable runtime snapshot.
    This is NOT a sandbox: approved code executes with the host's permissions.
    """
    import comfy_dependencies484 as official
    if req.get('approved') is not True or req.get('registry_approved486') is not True:raise ValueError('explicit Registry execution approval required')
    ready=combined_ready(root,base,req)
    if ready is None:raise ValueError('combined dependency candidate changed')
    candidate,site,fixed,roots,identity,nodes,row,cache,_=ready
    if not nodes or req.get('registry_nodes486')!=nodes or req.get('dependency_id')!=row['id']:raise ValueError('approved Registry candidate changed')
    sites=official.verify_into(row['plan'],identity,fixed,roots,candidate,site,cache,scratch)
    runtime=scratch/'registry-runtime';runtime.mkdir();dest=runtime/'custom_nodes';dest.mkdir()
    names=[]
    for n in nodes:
        pack=pack_dir(root_dir(base),n['id']);receipt=read_candidate(pack)
        if receipt is None or public(receipt)!=n:raise ValueError('approved node changed')
        name=n['id'];source=pack/(n['version']+'-'+n['sha256'])/'tree'
        target=dest/name;shutil.copytree(source,target)
        if inventory(target)!=receipt['files']:raise ValueError('node snapshot mismatch')
        names.append(name)
    if selected517(base)!=nodes:raise ValueError('node candidates changed during snapshot')
    return sites,runtime,names

# Workflow provenance is data, not a command or download URL. Only Registry IDs
# and exact stable versions may enter the existing archive acquisition path.
def workflow_records487(workflow):
    if not isinstance(workflow,dict):raise ValueError('invalid workflow object')
    records=set();graphs=0;count=0;subgraph_ids=set();pending=[]
    def walk(graph,depth=0):
        nonlocal graphs,count
        graphs+=1
        if depth>24 or graphs>512 or not isinstance(graph,dict):raise ValueError('workflow graph limit')
        nodes=graph.get('nodes')
        if not isinstance(nodes,list):raise ValueError('invalid workflow nodes')
        defs=graph.get('definitions',{})
        if not isinstance(defs,dict):raise ValueError('invalid workflow definitions')
        subs=defs.get('subgraphs',[])
        if not isinstance(subs,list):raise ValueError('invalid subgraphs')
        for sub in subs:
            if not isinstance(sub,dict) or not isinstance(sub.get('id'),str):raise ValueError('invalid subgraph')
            subgraph_ids.add(sub['id'])
        for node in nodes:
            count+=1
            if count>4096 or not isinstance(node,dict):raise ValueError('workflow node limit or invalid node')
            kind=node.get('type');props=node.get('properties',{})
            if not isinstance(props,dict):props={}
            pending.append((kind,props))
        for sub in subs:walk(sub,depth+1)
        extra=graph.get('extra',{})
        groups=extra.get('groupNodes',{}) if isinstance(extra,dict) else {}
        if not isinstance(groups,dict):raise ValueError('invalid group nodes')
        for group in groups.values():walk(group,depth+1)
    def record(kind,props):
        if not isinstance(kind,str) or not kind or len(kind)>256 or any(ord(c)<32 for c in kind):raise ValueError('invalid workflow node type')
        if kind in ('Reroute','Note','MarkdownNote') or kind.startswith(('workflow/','workflow>')):return
        vals=[]
        for k in ('cnr_id','ver','aux_id'):
            v=props.get(k,'')
            vals.append(v if isinstance(v,str) and len(v)<=256 else '!invalid!')
        records.add((kind,*vals))
        if len(records)>512:raise ValueError('workflow distinct node limit')
    if 'nodes' in workflow:
        walk(workflow)
        for kind,props in pending:
            if isinstance(kind,str) and kind in subgraph_ids:continue
            record(kind,props)
    else:
        prompt=workflow.get('prompt',workflow)
        if not isinstance(prompt,dict) or not prompt or len(prompt)>4096:raise ValueError('invalid API workflow')
        for node in prompt.values():
            if not isinstance(node,dict) or 'class_type' not in node:raise ValueError('invalid API workflow node')
            meta=node.get('_meta',{});record(node['class_type'],meta if isinstance(meta,dict) else {})
    return sorted(records)

def workflow_plan487(base,workflow):
    installed={n['id'].lower():n for n in candidates(base)}
    disabled=set(disabled517(base))
    packs={};unresolved=[];core=set();lookup={};latest={};github_hints=[]
    for kind,n,v,aux in workflow_records487(workflow):
        try:
            if n=='comfy-core':core.add(kind);continue
            if not n:
                if aux:
                    repo=github_repo488(aux)
                    github_hints.append(dict(type=kind,repo=repo,commit=v if GIT_SHA.fullmatch(v) else None))
                    raise ValueError('GitHub repository identified: '+repo+'; review using GitHub acquisition')
                if kind not in lookup:
                    try:
                        row=api('/comfy-nodes/'+urllib.parse.quote(kind,safe='')+'/node')
                        if row.get('status')!='NodeStatusActive':raise ValueError('Registry package not active')
                        lookup[kind]=(node_id(row['id']),None)
                    except Exception as exc:lookup[kind]=(None,str(exc)[:240])
                n,error=lookup[kind]
                if error:raise ValueError(error)
                if n=='comfy-core':core.add(kind);continue
                origin='name_lookup'
            else:origin='workflow_metadata'
            n=node_id(n).lower()
            if v:version(v)
            elif n in installed:v=installed[n]['version']
            else:
                if n not in latest:latest[n]=release(n)['version']
                v=latest[n]
            p=packs.setdefault(n,{'id':n,'versions':set(),'types':set(),'origins':set()})
            p['versions'].add(v);p['types'].add(kind);p['origins'].add(origin)
        except Exception as exc:unresolved.append({'type':kind,'reason':str(exc)[:300]})
    rows=[]
    for n,p in sorted(packs.items()):
        versions=sorted(p['versions']);old=installed.get(n)
        state='conflict' if len(versions)!=1 or old and old['version']!=versions[0] else ('disabled' if n in disabled else 'cached') if old else 'missing'
        rows.append(dict(id=n,versions=versions,types=sorted(p['types']),origins=sorted(p['origins']),state=state,cached_version=old['version'] if old else None))
    return dict(packs=rows,unresolved=unresolved,core=sorted(core),github_hints=github_hints,executed=False,runtime_ready=False)

def workflow_stage487(root,base,req):
    # Only a user-reviewed list of exact IDs/versions. Never re-resolve latest
    # during acquisition; never overwrite a different existing candidate.
    if req.get('approved') is not True:raise ValueError('workflow acquisition approval required')
    rows=req.get('packs')
    if not isinstance(rows,list) or not rows or len(rows)>512:raise ValueError('invalid workflow acquisition list')
    chosen={}
    for row in rows:
        if not isinstance(row,dict):raise ValueError('invalid package record')
        n=node_id(row['id']).lower();v=version(row['version'])
        if n=='comfy-core' or n in chosen:raise ValueError('invalid or duplicate package')
        chosen[n]=v
    done=[];errors=[]
    for n,v in sorted(chosen.items()):
        try:
            old={x['id'].lower():x for x in candidates(base)}.get(n)
            if old and old['version']!=v:raise ValueError('existing candidate version conflict')
            done.append(old if old else stage(base,n,v))
        except Exception as exc:errors.append({'id':n,'error':str(exc)[:500]})
    dependency=None;dependency_error=None
    if done and req.get('prepare_dependencies') is True:
        try:dependency=dependency_plan(root,base,dict(req,op='comfy_registry_dependencies485'))
        except Exception as exc:dependency_error=str(exc)[:500]
    return dict(acquired=done,errors=errors,dependency=dependency,dependency_error=dependency_error,executed=False,runtime_ready=False)

# Manager writes to an app-owned, per-session inbox. Never launch from this inbox.
# Import metadata only for nodes; re-fetch canonical artifacts through existing paths.
def manager_link490(p):
    return p.is_symlink() or (hasattr(p,'is_junction') and p.is_junction())

def manager_sessions490(base):
    p=base/'manager-sessions490'
    if manager_link490(base) or manager_link490(p):raise ValueError('linked Manager inbox')
    p.mkdir(exist_ok=True)
    if not p.is_dir():raise ValueError('invalid Manager inbox')
    return p

def manager_session490(base,session=None,create=False):
    root=manager_sessions490(base)
    if session is None:
        choices=[p for p in root.iterdir() if re.fullmatch(r'[0-9a-f]{32}',p.name) and not manager_link490(p) and p.is_dir()]
        if not choices:return None
        return max(choices,key=lambda p:(p.stat().st_mtime_ns,p.name))
    if not isinstance(session,str) or not re.fullmatch(r'[0-9a-f]{32}',session):raise ValueError('invalid Manager session ID')
    p=root/session
    if manager_link490(p):raise ValueError('linked Manager session')
    if create:p.mkdir() # never reuse a previously executed session
    if not p.is_dir():raise ValueError('missing Manager session')
    return p

def manager_text490(p,limit=128*1024):
    if manager_link490(p) or not p.is_file() or p.stat().st_size>limit:raise ValueError('invalid Manager metadata: '+p.name)
    return p.read_text(encoding='utf-8-sig')

def manager_node490(p):
    import configparser,tomllib
    if manager_link490(p) or not p.is_dir() or manager_link490(p/'__init__.py') or not (p/'__init__.py').is_file():raise ValueError('not a supported node directory')
    g=p/'.git'
    if g.exists() or manager_link490(g):
        if manager_link490(g) or not g.is_dir():raise ValueError('external Git worktree unsupported')
        cfg=configparser.ConfigParser(interpolation=None,strict=True)
        cfg.read_string(manager_text490(g/'config'))
        repo=github_repo488(cfg['remote "origin"']['url'].strip())
        head=manager_text490(g/'HEAD',4096).strip()
        if head.startswith('ref: '):
            ref=head[5:];bits=parts(ref)
            if bits[:2]!=['refs','heads'] or len(bits)<3:raise ValueError('unsupported Git HEAD')
            target=g
            for bit in bits:
                target=target/bit
                if manager_link490(target):raise ValueError('linked Git ref')
            if target.is_file():head=manager_text490(target,4096).strip()
            else:
                records=manager_text490(g/'packed-refs',2*1024**2).splitlines()
                matches=[line.split(' ',1)[0] for line in records if line.endswith(' '+ref) and not line.startswith(('#','^'))]
                if len(matches)!=1:raise ValueError('unresolved Git HEAD')
                head=matches[0]
        sha=git_sha488(head)
        return dict(kind='github',id=github_id488(repo),repo=repo,version=sha)
    # The official Manager uses .tracking + pyproject.toml for Registry installs.
    manager_text490(p/'.tracking',2*1024**2)
    project=tomllib.loads(manager_text490(p/'pyproject.toml'))['project']
    n=node_id(project['name']).lower();v=version(project['version'])
    if n=='comfy-core' or GIT_ID.fullmatch(n):raise ValueError('reserved Registry identity')
    return dict(kind='registry',id=n,version=v)

MODEL_SUFFIX490={'.safetensors','.gguf'}
def manager_path516(root,item):
    if "_manager_model_path516" in globals():return _manager_model_path516(root,item)
    from comfy_models478 import path_for
    return path_for(root,item)

def manager_models490(session,base,only=None):
    root=session/'models';dest=base/'comfy-models-v1'/'models';rows=[];skipped=[]
    if manager_link490(root):raise ValueError('linked Manager model root')
    if not root.exists():return rows,skipped
    if not root.is_dir():raise ValueError('invalid Manager model root')
    if manager_link490(dest.parent) or manager_link490(dest):raise ValueError('linked common model root')
    for folder,dirs,files in os.walk(root,followlinks=False):
        parent=Path(folder)
        for d in list(dirs):
            if manager_link490(parent/d):dirs.remove(d);skipped.append(dict(path=(parent/d).relative_to(root).as_posix(),reason='linked directory'))
        for name in files:
            p=parent/name;rel=p.relative_to(root).as_posix()
            if only is not None and unicodedata.normalize('NFC',rel).casefold()!=unicodedata.normalize('NFC',only).casefold():continue
            if len(rows)+len(skipped)>=4096:raise ValueError('Manager model inventory limit')
            try:
                bits=parts(rel)
                if len(bits)<2 or p.suffix.lower() not in MODEL_SUFFIX490 or manager_link490(p) or not p.is_file() or p.stat().st_size<=0:raise ValueError('unsupported or incomplete model file')
                item=dict(directory=bits[0],name='/'.join(bits[1:]));target=manager_path516(dest,item)
                size=p.stat().st_size;h=digest(p)
                if p.stat().st_size!=size:raise ValueError('model changed during scan')
                state='missing' if not target.exists() else 'cached' if target.stat().st_size==size and digest(target)==h else 'conflict'
                rows.append(dict(path=rel,sha256=h,size=size,state=state))
            except Exception as exc:skipped.append(dict(path=rel,reason=str(exc)[:300]))
    counts={}
    for r in rows:
        key=unicodedata.normalize('NFC',r['path']).casefold();counts[key]=counts.get(key,0)+1
    for r in rows:
        if counts[unicodedata.normalize('NFC',r['path']).casefold()]>1:r['state']='conflict'
    return sorted(rows,key=lambda r:r['path']),sorted(skipped,key=lambda r:r['path'])

def manager_plan490(base,session=None):
    p=manager_session490(base,session);nodes=[];skipped=[]
    if p is None:return dict(session=None,nodes=[],models=[],skipped=[],executed=False,runtime_ready=False)
    return manager_plan_data516(base,p,p.name)

def manager_plan_data516(base,p,session,kind=None,only=None):
    nodes=[];skipped=[]
    custom=p/'custom_nodes'
    if manager_link490(custom):raise ValueError('linked Manager node root')
    old={n['id'].lower():n for n in candidates(base)}
    if kind!='model' and custom.exists():
        if not custom.is_dir():raise ValueError('invalid Manager node root')
        for entry in sorted(custom.iterdir()):
            if len(nodes)+len(skipped)>=512:raise ValueError('Manager node inventory limit')
            if entry.name.startswith('.') or entry.name=='__pycache__':continue
            try:
                parts(entry.name);row=manager_node490(entry);cached=old.get(row['id'])
                state='missing' if cached is None else 'cached' if cached['version']==row['version'] else 'conflict'
                nodes.append(dict(row,folder=entry.name,state=state))
            except Exception as exc:skipped.append(dict(path='custom_nodes/'+entry.name,reason=str(exc)[:300]))
    counts={}
    for n in nodes:counts[n['id']]=counts.get(n['id'],0)+1
    for n in nodes:
        if counts[n['id']]>1:n['state']='conflict'
    models,mskip=manager_models490(p,base,only=only) if kind!='node' else ([],[]);skipped.extend(mskip)
    return dict(session=session,nodes=nodes,models=models,skipped=skipped,executed=False,runtime_ready=False)

def manager_copy_model490(session,base,row):
    import os
    if any(manager_link490(p) for p in (base/'comfy-models-v1',base/'comfy-models-v1/models',session,session/'models')):raise ValueError('linked model root')
    bits=parts(row['path']);src=manager_path516(session/'models',dict(directory=bits[0],name='/'.join(bits[1:])))
    dest=base/'comfy-models-v1'/'models';item=dict(directory=bits[0],name='/'.join(bits[1:]));p=manager_path516(dest,item)
    if p.exists():raise ValueError('model target already exists')
    p.parent.mkdir(parents=True,exist_ok=True);p=manager_path516(dest,item)
    fd,tmp=tempfile.mkstemp(prefix='.avs-manager-',suffix='.part',dir=p.parent);tmp=Path(tmp)
    try:
        h=hashlib.sha256();size=0
        with os.fdopen(fd,'wb') as out,src.open('rb') as inp:
            for chunk in iter(lambda:inp.read(1024*1024),b''):
                size+=len(chunk);h.update(chunk);out.write(chunk)
                if size>row['size']:raise ValueError('Manager model changed')
            out.flush();os.fsync(out.fileno())
        if size!=row['size'] or h.hexdigest()!=row['sha256']:raise ValueError('Manager model changed')
        # Atomic no-clobber publication; fail closed if filesystem lacks hard links.
        os.link(tmp,manager_path516(dest,item))
        return dict(row,state='imported')
    finally:tmp.unlink(missing_ok=True)

def manager_stage490(root,base,req):
    if req.get('approved') is not True:raise ValueError('Manager import approval required')
    session=req.get('session')
    if not isinstance(session,str):raise ValueError('Manager session required')
    plan=manager_plan490(base,session);nodes=req.get('nodes');models=req.get('models')
    if not isinstance(nodes,list) or not isinstance(models,list) or not (nodes or models):raise ValueError('empty Manager import selection')
    # The reviewed set must still be identical; never accept an arbitrary path or URL.
    for items,key in ((nodes,'nodes'),(models,'models')):
        if len(items)>len(plan[key]) or any(not isinstance(r,dict) or r not in plan[key] or r['state']!='missing' for r in items) or len({json.dumps(r,sort_keys=True) for r in items})!=len(items):raise ValueError('Manager import candidate changed')
    done=[];imported=[];errors=[]
    for row in nodes:
        try:
            if row['kind']=='github':
                github_plan488(row['repo'],row['version'])
                result=github_stage488(base,row['repo'],row['version'],False)
            else:result=stage(base,row['id'],row['version'])
            done.append(result)
        except Exception as exc:errors.append(dict(path=row['folder'],error=str(exc)[:500]))
    for row in models:
        try:imported.append(manager_copy_model490(manager_session490(base,session),base,row))
        except Exception as exc:errors.append(dict(path=row['path'],error=str(exc)[:500]))
    dependency=None;dependency_error=None
    if done and req.get('prepare_dependencies') is True:
        try:dependency=dependency_plan(root,base,dict(req,op='comfy_registry_dependencies485'))
        except Exception as exc:dependency_error=str(exc)[:500]
    return dict(acquired=done,models=imported,errors=errors,dependency=dependency,dependency_error=dependency_error,executed=False,runtime_ready=False)

def dispatch(root,base,req):
    op=req['op']
    if op=='comfy_registry_manager_plan490':return manager_plan490(base,req.get('session'))
    if op=='comfy_registry_manager_stage490':return manager_stage490(root,base,req)
    if op=='comfy_registry_github_plan488':return github_plan488(req['repo'],req.get('commit'))
    if op=='comfy_registry_github_stage488':
        if req.get('approved') is not True:raise ValueError('GitHub acquisition approval required')
        result=github_stage488(base,req['repo'],req['commit'],req.get('track_default',False))
        if req.get('prepare_dependencies') is True:
            try:result['dependency']=dependency_plan(root,base,dict(req,op='comfy_registry_dependencies485'))
            except Exception as exc:result['dependency_error']=str(exc)[:500]
        return result
    if op=='comfy_registry_workflow_plan487':return workflow_plan487(base,req['workflow'])
    if op=='comfy_registry_workflow_stage487':return workflow_stage487(root,base,req)
    if op=='comfy_registry_status486':return combined_status(root,base,req)
    if op=='comfy_registry_search485':return search(req.get('query',''),req.get('page',1))
    if op=='comfy_registry_stage485':return stage(base,req['id'],req.get('version'))
    if op=='comfy_registry_list485':return selection517(base)
    if op=='comfy_registry_selection517':return selection517(base,req)
    if op=='comfy_registry_refresh485':return refresh(base)
    if op in ('comfy_registry_plan485','comfy_registry_dependencies485'):return dependency_plan(root,base,req)
    raise ValueError('unsupported Registry operation')
