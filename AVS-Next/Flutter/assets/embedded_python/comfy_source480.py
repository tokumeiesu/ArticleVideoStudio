"""App-owned, data-only upstream preparation. Never imports downloaded code."""
import hashlib, json, os, re, shutil, stat, tempfile, unicodedata, zipfile
from pathlib import Path

MAX_ARCHIVE=512*1024**2
MAX_TOTAL=2*1024**3
MAX_FILE=256*1024**2
MAX_ENTRIES=30000
HEX=re.compile(r'[0-9a-f]{64}')
COMMIT=re.compile(r'[0-9a-f]{40}')

def digest(p):
    h=hashlib.sha256()
    with p.open('rb') as f:
        for chunk in iter(lambda:f.read(1024*1024),b''):h.update(chunk)
    return h.hexdigest()

def plain(p):
    return p.is_file() and not p.is_symlink()

def read_json(p,limit):
    if not plain(p) or p.stat().st_size>limit:raise ValueError('invalid receipt')
    return json.loads(p.read_text(encoding='utf-8'))

def parts(name):
    if len(name)>1024 or any(ord(c)<32 or c in '\\:<>"|?*' for c in name):raise ValueError('unsafe ZIP path')
    bits=name.rstrip('/').split('/')
    for b in bits:
        if not b or b in ('.','..') or b.endswith((' ','.')) or re.fullmatch(r'(?i:CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])',b.split('.')[0]):raise ValueError('unsafe ZIP component')
    return bits

def summary(tree):
    for name in ('main.py','nodes.py','requirements.txt','comfy/model_management.py'):
        if not plain(tree/name):raise ValueError('missing upstream entry: '+name)
    req=tree/'requirements.txt'
    if req.stat().st_size>128*1024:raise ValueError('requirements too large')
    requirements=[line.strip() for line in req.read_text(encoding='utf-8-sig').splitlines() if line.strip() and not line.lstrip().startswith('#')]
    # Preserve raw requirements, including markers, extras, unknown or future syntax.
    frontend=[x for x in requirements if re.match(r'(?i)^comfyui[-_]frontend[-_]package(?=\s|[=<>!~;\[]|$)',x)]
    # Compile entrypoint syntax in this actual embedded interpreter without execution.
    for name in ('main.py','nodes.py','comfy/model_management.py'):
        p=tree/name
        if p.stat().st_size>8*1024**2:raise ValueError('entrypoint too large')
        compile(p.read_bytes(),name,'exec',dont_inherit=True)
    return {'requirements':requirements,'frontend':frontend,'syntax_checked':True,'executed':False,'runtime_ready':False}

def inventory(tree):
    if tree.is_symlink() or not tree.is_dir():raise ValueError('invalid prepared tree')
    result={}
    for p in tree.rglob('*'):
        if p.is_symlink():raise ValueError('prepared source link')
        if p.is_dir():continue
        if not plain(p):raise ValueError('prepared source special file')
        result[p.relative_to(tree).as_posix()]=digest(p)
        if len(result)>MAX_ENTRIES:raise ValueError('source inventory limit')
    return result

def prepare(root,commit):
    root=Path(root)
    if not root.is_absolute() or root.name!='comfy-upstream-v1' or root.is_symlink() or not root.is_dir() or not isinstance(commit,str) or not COMMIT.fullmatch(commit):raise ValueError('invalid upstream store')
    candidate=root/commit
    if candidate.is_symlink() or not candidate.is_dir():raise ValueError('invalid upstream candidate')
    archive=candidate/'source.zip';receipt=read_json(candidate/'receipt.json',8192)
    if receipt.get('schema')!=1 or receipt.get('commit')!=commit or receipt.get('executed') is not False or not isinstance(receipt.get('sha256'),str) or not HEX.fullmatch(receipt['sha256']) or not plain(archive) or archive.stat().st_size!=receipt.get('bytes') or archive.stat().st_size>MAX_ARCHIVE or digest(archive)!=receipt['sha256']:raise ValueError('upstream source receipt mismatch')
    dest=candidate/'prepared480'
    if dest.exists() or dest.is_symlink():
        if dest.is_symlink() or not dest.is_dir():raise ValueError('invalid prepared directory')
        previous=read_json(dest/'receipt.json',8*1024**2)
        if previous.get('schema')!=1 or previous.get('commit')!=commit or previous.get('source_sha256')!=receipt['sha256'] or previous.get('files')!=inventory(dest/'tree'):raise ValueError('prepared source changed; not overwritten')
        return dict(summary(dest/'tree'),commit=commit,files=len(previous['files']),reused=True)
    stage=Path(tempfile.mkdtemp(prefix='.prepare480-',dir=candidate));tree=stage/'tree';tree.mkdir()
    try:
        with zipfile.ZipFile(archive) as z:
            entries=z.infolist()
            if not entries or len(entries)>MAX_ENTRIES:raise ValueError('ZIP entry count')
            expected='ComfyUI-'+commit; seen={}; explicit=set(); total=0
            for info in entries:
                name=info.orig_filename
                if '\x00' in name or name!=info.filename:raise ValueError('invalid ZIP name')
                bits=parts(name);mode=stat.S_IFMT(info.external_attr>>16)
                if bits[0]!=expected or mode not in (0,stat.S_IFREG,stat.S_IFDIR) or (mode==stat.S_IFDIR and not info.is_dir()) or (mode==stat.S_IFREG and info.is_dir()) or info.flag_bits&1 or info.compress_type not in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED):raise ValueError('unsupported ZIP entry')
                if info.is_dir() and info.file_size:raise ValueError('directory with payload')
                rel=bits[1:]
                if not rel:
                    if not info.is_dir():raise ValueError('invalid archive root')
                    continue
                for i in range(1,len(rel)+1):
                    path='/'.join(rel[:i]);key=unicodedata.normalize('NFC',path).casefold();kind='dir' if i<len(rel) or info.is_dir() else 'file'
                    if key in seen and seen[key]!=(path,kind):raise ValueError('ZIP collision')
                    seen[key]=(path,kind)
                full='/'.join(rel)
                if full in explicit:raise ValueError('duplicate ZIP entry')
                explicit.add(full)
                target=tree.joinpath(*rel)
                if info.is_dir():target.mkdir(parents=True,exist_ok=True);continue
                total+=info.file_size
                if info.file_size>MAX_FILE or total>MAX_TOTAL:raise ValueError('source expansion limit')
                target.parent.mkdir(parents=True,exist_ok=True)
                count=0
                with z.open(info) as src,target.open('xb') as out:
                    for chunk in iter(lambda:src.read(1024*1024),b''):
                        count+=len(chunk)
                        if count>info.file_size:raise ValueError('ZIP length mismatch')
                        out.write(chunk)
                if count!=info.file_size:raise ValueError('ZIP length mismatch')
        result=summary(tree);files=inventory(tree)
        if digest(archive)!=receipt['sha256']:raise ValueError('source changed during preparation')
        (stage/'receipt.json').write_text(json.dumps({'schema':1,'commit':commit,'source_sha256':receipt['sha256'],'files':files,'executed':False},ensure_ascii=False),encoding='utf-8')
        if dest.exists() or dest.is_symlink():raise ValueError('prepared destination appeared')
        stage.rename(dest)
        return dict(result,commit=commit,files=len(files),reused=False)
    finally:
        if stage.exists():shutil.rmtree(stage)

def dispatch(raw):
    try:
        req=json.loads(raw)
        if set(req)!={'op','root','commit'} or req['op']!='comfy_source_prepare480':raise ValueError('unsupported upstream preparation operation')
        return json.dumps({'ok':True,'recipe':prepare(req['root'],req['commit'])},ensure_ascii=False)
    except Exception as e:return json.dumps({'ok':False,'error':str(e)[:1000]},ensure_ascii=False)

# Deferred Manager requirements are data only; never execute pip or an sdist.
def manager_rows519(rows):
    from _avs_packaging_e11c.requirements import Requirement
    if not isinstance(rows,list) or len(rows)>128:raise ValueError('Manager deferred requirement count')
    result=set()
    for raw in rows:
        if not isinstance(raw,str) or not 0<len(raw)<=512 or any(ord(c)<32 for c in raw):raise ValueError('invalid deferred requirement')
        r=Requirement(raw)
        if r.url:raise ValueError('direct URL deferred requirement unsupported')
        result.add(str(r))
    return sorted(result)


def manager_read519(path):
    if not path.exists() and not path.is_symlink():return []
    if path.resolve()!=path:raise ValueError('linked Manager requirements')
    row=read_json(path,128*1024)
    if not isinstance(row,dict) or row.get('schema')!=1:raise ValueError('invalid Manager requirements receipt')
    return manager_rows519(row['requirements'])


def manager_write519(path,rows):
    rows=manager_rows519(rows)
    if path.resolve()!=path or not path.parent.is_dir():raise ValueError('invalid Manager requirements path')
    fd,name=tempfile.mkstemp(prefix='.manager519-',dir=path.parent)
    try:
        with os.fdopen(fd,'w',encoding='utf-8') as f:
            json.dump(dict(schema=1,requirements=rows),f);f.flush();os.fsync(f.fileno())
        os.replace(name,path)
    finally:
        if os.path.exists(name):os.unlink(name)
    return rows

# Deferred Git clone intents are not repositories and never claim clone success.
def manager_git_repo520(url):
    if not isinstance(url,str) or not re.fullmatch(r'https://github\.com/[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9_.-]{1,100}(?:/)?',url):
        raise ValueError('only public HTTPS GitHub repository requests supported')
    repo=url[len('https://github.com/'):].rstrip('/').removesuffix('.git').lower()
    if repo.split('/')[1] in ('','.','..'):raise ValueError('invalid GitHub repository')
    return repo


def manager_git_rows520(rows):
    if not isinstance(rows,list) or len(rows)>64:raise ValueError('Git request count')
    out=set()
    for repo in rows:
        if not isinstance(repo,str) or manager_git_repo520('https://github.com/'+repo)!=repo:raise ValueError('invalid Git request repository')
        out.add(repo)
    return sorted(out)


def manager_git_read520(path):
    if not path.exists() and not path.is_symlink():return []
    if path.resolve()!=path:raise ValueError('linked Git request receipt')
    row=read_json(path,32768)
    if not isinstance(row,dict) or row.get('schema')!=1:raise ValueError('invalid Git request receipt')
    return manager_git_rows520(row['repos'])


def manager_git_write520(path,rows):
    rows=manager_git_rows520(rows)
    if path.resolve()!=path or not path.parent.is_dir():raise ValueError('invalid Git request path')
    fd,name=tempfile.mkstemp(prefix='.git520-',dir=path.parent)
    try:
        with os.fdopen(fd,'w',encoding='utf-8') as f:
            json.dump(dict(schema=1,repos=rows),f);f.flush();os.fsync(f.fileno())
        os.replace(name,path)
    finally:
        if os.path.exists(name):os.unlink(name)
    return rows
