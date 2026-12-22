"""Opt-in build-time iOS wheel -> Frameworks adapter. No on-device native download.
Supports ordinary device MH_DYLIB Python extensions; opt-in torch closure also
collects torch/lib support dylibs for pre-signing relocation.
The normal iOS signer must sign the resulting bundle; staging is not signing.
"""
import hashlib,json,os,re,shutil,stat,subprocess,sys,tempfile,unicodedata,urllib.request,zipfile
from email.parser import BytesParser
from pathlib import Path
from urllib.parse import urlsplit,unquote
import ios_python_bundle as legacy
import ios_ditto as ditto
import torch_framework504 as relocation
MAX_WHEEL=512*1024**2;MAX_TOTAL=2*1024**3
HEX=re.compile(r'[a-f0-9]{64}')


def packaging(assets):
    vendor=assets/'Packaging-E11c-25.0.zip'
    if legacy.digest(vendor)!='1fa7d13c59c6bc7ee8b22ade97c7e6de1bec706acb409b656f34ea8746a1c204':raise ValueError('packaging archive hash mismatch')
    sys.path.insert(0,str(vendor))
    try:
        from _avs_packaging_e11c.utils import canonicalize_name,parse_wheel_filename
        from _avs_packaging_e11c.tags import parse_tag
        return canonicalize_name,parse_wheel_filename,parse_tag
    finally:sys.path.pop(0)


def validate_lock(lock,assets,*,allow_pure=False,local_torch=None):
    canon,parse,_=packaging(assets)
    if lock.get('schema')!=1 or not re.fullmatch('[a-f0-9]{40}',lock.get('commit','')) or not HEX.fullmatch(lock.get('closure_id','')):raise ValueError('invalid iOS native lock identity')
    t=lock['target'];py=list(map(int,legacy.VERSION.split('.')[:2]));abi='cp'+''.join(map(str,py))
    if (t.get('os'),t.get('arch'),t.get('minimum'),t.get('python'),t.get('abi'))!=('ios','arm64_iphoneos',[16,0],py,abi) or t.get('python_full_version')!=legacy.VERSION:raise ValueError('iOS build Python or ABI differs from lock')
    rows=lock['wheels'];seen=set();total=0
    if not isinstance(rows,list) or not 0<len(rows)<=256:raise ValueError('empty or oversized iOS native wheel lock')
    for w in rows:
        fn=w['filename'];name,v,_,tags=parse(fn);u=urlsplit(w['url']);size=w['size']
        if not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',fn) or name!=w['name'] or str(v)!=w['version'] or name in seen or not HEX.fullmatch(w['sha256']) or type(size) is not int or not 0<size<=MAX_WHEEL:raise ValueError('invalid iOS locked wheel descriptor')
        local_ok=(local_torch is not None and w==local_torch and name=='torch' and w['url']=='avs-local:'+w['sha256']+'/'+fn)
        if not local_ok and (u.scheme!='https' or u.netloc!='files.pythonhosted.org' or not u.path.startswith('/packages/') or unquote(u.path.rsplit('/',1)[-1])!=fn or u.query or u.fragment):raise ValueError('invalid iOS locked wheel origin')
        def compatible(tag):
            m=re.fullmatch(r'ios_(\d+)_(\d+)_arm64_iphoneos',tag.platform)
            stable=re.fullmatch(r'cp3(\d+)',tag.interpreter)
            return bool(m and [int(m[1]),int(m[2])]<=[16,0] and ((tag.abi==abi and tag.interpreter==abi) or (tag.abi=='abi3' and stable and 2<=int(stable[1])<=py[1])))
        if not any(compatible(tag) or (allow_pure and tag.abi=='none' and tag.platform=='any' and tag.interpreter in ('py3',abi.replace('cp','py'))) for tag in tags):raise ValueError('wheel is not compatible with iPhoneOS target')
        seen.add(name);total+=size
    if total>MAX_TOTAL:raise ValueError('wheel lock aggregate limit')
    return rows


def acquire(w,cache):
    cache.mkdir(parents=True,exist_ok=True);target=cache/w['filename']
    def valid(p):return p.is_file() and not p.is_symlink() and p.stat().st_size==w['size'] and legacy.digest(p)==w['sha256']
    if valid(target):return target
    if target.exists() or target.is_symlink():raise ValueError('cached iOS wheel hash mismatch')
    fd,tmp=tempfile.mkstemp(prefix='.wheel-',dir=cache);tmp=Path(tmp)
    try:
        with os.fdopen(fd,'wb') as out,urllib.request.urlopen(w['url'],timeout=90) as r:
            if r.geturl()!=w['url']:raise ValueError('unexpected iOS wheel redirect')
            n=0
            while data:=r.read(1024*1024):
                n+=len(data)
                if n>w['size']:raise ValueError('wheel exceeds lock size')
                out.write(data)
        if not valid(tmp):raise ValueError('iOS wheel hash mismatch')
        os.replace(tmp,target);return target
    finally:tmp.unlink(missing_ok=True)


def module_symbol(p,name):
    # Native host tool, never executes the wheel. Reject support dylibs that are
    # not Python extension modules. They need explicit install-name handling.
    text=subprocess.check_output(['xcrun','--sdk','iphoneos','nm','-gU',str(p)],text=True,timeout=60)
    if not any(line.split() and line.split()[-1]=='_PyInit_'+name for line in text.splitlines()):raise ValueError('no Python module export: '+name)


def stage_wheel(stage,w,p,assets,symbol_check=module_symbol,*,pure=False,expected_metadata=None,native_images=None):
    canon,parse,parse_tag=packaging(assets);std=stage/'python/lib'/('python'+'.'.join(legacy.VERSION.split('.')[:2]));existing={x.name.split('.')[0].casefold() for x in std.iterdir()};seen=set();paths={};total=0;extensions=[]
    if p.is_symlink() or not p.is_file() or p.stat().st_size!=w['size'] or legacy.digest(p)!=w['sha256']:raise ValueError('iOS wheel hash mismatch')
    with zipfile.ZipFile(p) as z:
        infos=z.infolist();meta=[];wheel=[]
        if not 0<len(infos)<=30000:raise ValueError('wheel entry limit')
        for i in infos:
            n=i.orig_filename;bits=n.rstrip('/').split('/');key=unicodedata.normalize('NFC','/'.join(bits)).casefold();mode=stat.S_IFMT(i.external_attr>>16)
            if n!=i.filename or not all(re.fullmatch(r'[A-Za-z0-9_.+ -]{1,240}',b) and b not in ('.','..') and not b.endswith((' ','.')) for b in bits) or key in seen or i.flag_bits&1 or mode not in (0,stat.S_IFREG,stat.S_IFDIR) or (mode==stat.S_IFDIR and not i.is_dir()) or (mode==stat.S_IFREG and i.is_dir()) or i.compress_type not in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED):raise ValueError('unsafe iOS wheel path')
            seen.add(key)
            for j in range(1,len(bits)+1):
                rel='/'.join(bits[:j]);k=rel.casefold();kind='dir' if j<len(bits) or i.is_dir() else 'file'
                if k in paths and paths[k]!=(rel,kind):raise ValueError('iOS wheel path collision')
                paths[k]=(rel,kind)
            if bits[0].split('.')[0].casefold() in existing or bits[0].startswith('_avs_') or bits[0].endswith('.data') or re.search(r'\.(pth|pyc|pyo|exe|dll|pyd|a|fwork|origin)$',n,re.I) or (n.lower().endswith('.dylib') and (native_images is None or pure or w['name']!='torch' or not relocation.support_path(Path(n)))):raise ValueError('unsupported or conflicting iOS wheel layout: '+n)
            if i.is_dir():
                if i.file_size:raise ValueError('directory payload')
                continue
            total+=i.file_size
            if i.file_size>MAX_WHEEL or total>MAX_TOTAL:raise ValueError('wheel expansion limit')
            if len(bits)==2 and bits[0].endswith('.dist-info'):
                if bits[1]=='METADATA':meta.append(i)
                if bits[1]=='WHEEL':wheel.append(i)
        if len(meta)!=1 or len(wheel)!=1 or any(i.file_size>512*1024 for i in meta+wheel) or meta[0].filename.split('/')[0]!=wheel[0].filename.split('/')[0]:raise ValueError('iOS wheel metadata missing')
        m=BytesParser().parsebytes(z.read(meta[0]));wm=BytesParser().parsebytes(z.read(wheel[0]))
        if canon(m.get('Name',''))!=w['name'] or m.get('Version')!=w['version'] or wm.get('Root-Is-Purelib','').lower()!=('true' if pure else 'false') or set().union(*(parse_tag(t) for t in wm.get_all('Tag',[])))!=parse(w['filename'])[3]:raise ValueError('iOS wheel metadata mismatch')
        from _avs_packaging_e11c.specifiers import SpecifierSet
        if not SpecifierSet(m.get('Requires-Python','')).contains(legacy.VERSION,prereleases=True):raise ValueError('iOS wheel Python version mismatch')
        if expected_metadata is not None:
            from _avs_packaging_e11c.requirements import Requirement
            actual=dict(requires_dist=sorted(set(str(Requirement(x)) for x in m.get_all('Requires-Dist',[]))),provides_extra=sorted(set(canon(x) for x in m.get_all('Provides-Extra',[]))),requires_python=str(SpecifierSet(m.get('Requires-Python',''))))
            if actual!=expected_metadata:raise ValueError('iOS wheel dependency metadata mismatch')
        for i in infos:
            if i.is_dir():continue
            rel=Path(i.filename);out=std/rel;out.parent.mkdir(parents=True,exist_ok=True)
            with z.open(i) as src,out.open('xb') as dst:shutil.copyfileobj(src,dst,1024*1024)
            if out.stat().st_size!=i.file_size:raise ValueError('wheel expanded size mismatch')
            if out.suffix=='.so':
                if pure:raise ValueError('native extension in pure iOS wheel')
                name=out.name.split('.')[0];components=[*rel.parts[:-1],name]
                if not all(re.fullmatch('[A-Za-z_][A-Za-z0-9_]*',x) for x in components) or not re.fullmatch(re.escape(name)+r'(?:\.cpython-315-ios|\.abi3)?\.so',out.name):raise ValueError('unsupported extension filename: '+str(rel))
                full='.'.join(components);symbol_check(out,name)
                marker=out.with_suffix('.fwork');origin=marker.relative_to(stage).as_posix()
                binary=legacy.framework(stage,full,out,origin=origin)
                with marker.open('x',encoding='utf8') as f:f.write(binary.relative_to(stage).as_posix())
                out.unlink();extensions.append(full)
                if native_images is not None:native_images.append(dict(name=full,original=rel.as_posix(),binary=binary,support=False))
            elif out.suffix=='.dylib':
                relocation.stage_support(stage,rel,out,native_images)
            else:
                with out.open('rb') as f:magic=f.read(4)
                if ditto.native_magic(out) or magic.startswith((b'\x7fELF',b'MZ')):raise ValueError('unexpected native wheel resource: '+str(rel))
    if (not pure and not extensions) or legacy.digest(p)!=w['sha256']:raise ValueError('iOS wheel missing extensions or changed')
    return dict(name=w['name'],version=w['version'],extensions=extensions,expanded_bytes=total)


def prepare(ctx,stage):
    raw=os.environ.get('AVS_NEXT_IOS_NATIVE_LOCK496')
    if not raw:return None
    lock_path=Path(raw)
    if not lock_path.is_absolute() or lock_path.is_symlink() or not lock_path.is_file() or lock_path.stat().st_size>1024*1024:raise ValueError('invalid explicit iOS native lock file')
    lock=json.loads(lock_path.read_text(encoding='utf8'));assets=ctx.source/'Flutter/assets/embedded_python';rows=validate_lock(lock,assets)
    cache=ctx.source.parent/'RuntimeCache/iOSPython264/native496';report=[];total=0
    # The enclosing builder uses an isolated work tree; failures stop the build.
    for w in rows:
        item=stage_wheel(stage,w,acquire(w,cache),assets);report.append(item);total+=item['expanded_bytes']
        if total>MAX_TOTAL:raise ValueError('iOS native expansion aggregate limit')
    return dict(closure_id=lock['closure_id'],wheels=report,blockers=lock.get('blockers',[]),signed=False,runtime_ready=False)
