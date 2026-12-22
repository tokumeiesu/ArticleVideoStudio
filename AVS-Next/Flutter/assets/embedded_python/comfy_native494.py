"""Mobile native wheel candidate acquisition. No native loading or code execution.
Android archives are retained after structural and ABI audit. iOS candidates are
build inputs only, never dynamically loaded into the signed application.
"""
if 'status493' not in globals():
    from comfy_mobile493 import (context493,status493,stable493,meta493,read_json,plain,digest,parts,HEX,WHEEL493,TOTAL493,dispatch as dispatch493)
    from _avs_packaging_e11c.utils import canonicalize_name,parse_wheel_filename
    from _avs_packaging_e11c.version import Version
    from _avs_packaging_e11c.specifiers import SpecifierSet
    from _avs_packaging_e11c.tags import parse_tag
else:
    dispatch493=dispatch
import sysconfig, platform, struct, hashlib, json, os, re, shutil, stat, sys, tempfile, unicodedata, zipfile
from pathlib import Path
from email.parser import BytesParser
from urllib.parse import urlsplit,unquote


def target494():
    # Both AVS mobile builds currently ship standard GIL-enabled ARM64 CPython.
    if sys.implementation.name!='cpython' or sysconfig.get_config_var('Py_GIL_DISABLED') or sysconfig.get_config_var('Py_DEBUG'):
        raise ValueError('unsupported mobile Python ABI')
    machine=platform.machine().lower()
    if machine not in ('aarch64','arm64'):raise ValueError('unsupported mobile CPU: '+machine)
    py=list(sys.version_info[:2]);abi='cp'+''.join(map(str,py))
    if sys.platform=='android':
        api=sys.getandroidapilevel()
        if type(api) is not int or api<21:raise ValueError('unknown Android CPython build API')
        return dict(os='android',arch='arm64_v8a',api=api,python=py,abi=abi,python_full_version=platform.python_version(),policy='archive-only')
    if sys.platform=='ios':
        # The existing iOS build adapter targets physical ARM64 devices, iOS 16.
        if platform.ios_ver().is_simulator:raise ValueError('iOS simulator is not an AVS release target')
        return dict(os='ios',arch='arm64_iphoneos',minimum=[16,0],python=py,abi=abi,python_full_version=platform.python_version(),policy='signed-build-required')
    raise ValueError('mobile native candidates require Android or iOS')


def compatible494(tag,t):
    # Conservative: exact regular CPython ABI, or stable ABI from an older/equal minor.
    abi=tag.abi;interp=tag.interpreter
    exact=interp==t['abi'] and abi==t['abi']
    stable=re.fullmatch(r'cp3(\d+)',interp) if abi=='abi3' else None
    if not exact and not (stable and t['python'][0]==3 and 2<=int(stable[1])<=t['python'][1]):return False
    if t['os']=='android':
        m=re.fullmatch(r'android_(\d+)_arm64_v8a',tag.platform)
        return bool(m and 21<=int(m[1])<=t['api'])
    if t['os']=='ios':
        m=re.fullmatch(r'ios_(\d+)_(\d+)_arm64_iphoneos',tag.platform)
        return bool(m and [int(m[1]),int(m[2])]<=t['minimum'])
    return False


def wheel494(f,n,v,t):
    try:
        if f.get('packagetype')!='bdist_wheel' or f.get('yanked') is not False:return None
        fn=f['filename'];name,version,_,tags=parse_wheel_filename(fn)
        if name!=n or str(version)!=v or not any(compatible494(tag,t) for tag in tags):return None
        if not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',fn) or not SpecifierSet(f.get('requires_python') or '').contains(t['python_full_version'],prereleases=True):return None
        size=f['size'];sha=f['digests']['sha256'];url=f['url'];u=urlsplit(url)
        if type(size) is not int or not 0<size<=WHEEL493 or not HEX.fullmatch(sha) or u.scheme!='https' or u.netloc!='files.pythonhosted.org' or not u.path.startswith('/packages/') or unquote(u.path.rsplit('/',1)[-1])!=fn or u.query or u.fragment:return None
        return dict(name=n,version=v,filename=fn,size=size,sha256=sha,url=url)
    except (ValueError,TypeError,KeyError,AttributeError):return None


def select494(name,spec,raw,t):
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',name) or canonicalize_name(raw['info']['name'])!=name:raise ValueError('native catalog identity mismatch')
    releases=raw['releases'];s=SpecifierSet(spec);choices=[]
    if len(releases)>4096:raise ValueError('native release catalog limit')
    for v,files in releases.items():
        try:
            if str(Version(v))!=v or not s.contains(v):continue
        except ValueError:continue
        for f in files:
            if (w:=wheel494(f,name,v,t)):choices.append(w)
    # Stable deterministic ordering, exact ABI preferred to abi3 for equal version.
    if not choices:return None
    return max(choices,key=lambda w:(Version(w['version']),any(tag.abi==t['abi'] for tag in parse_wheel_filename(w['filename'])[3]),w['filename']))


def context494(req):
    identity,_,_,pure_store=context493(req);prior=status493(req)
    if not prior.get('id'):raise ValueError('verified mobile dependency candidate required')
    t=target494();blocked={}
    for issue in prior['blockers']:
        m=re.fullmatch(r'no compatible pure wheel \(native/build required or unavailable\): ([a-z0-9][a-z0-9-]{0,79}) (.*)',issue)
        if m:
            name,spec=m.groups();blocked[name]=str(SpecifierSet(spec))
    store=pure_store.parent/'mobile-native494'
    if store.is_symlink() or store.exists() and not store.is_dir():raise ValueError('invalid native candidate store')
    store.mkdir(exist_ok=True)
    return dict(identity=identity,pure_id=prior['id'],target=t,blocked=blocked),store


def plan494(req):
    context,_=context494(req);raws=req.get('catalog',{})
    if set(raws)-set(context['blocked']):raise ValueError('unexpected native catalog')
    for name in sorted(context['blocked']):
        if name not in raws:return dict(state='metadata',name=name)
    rows=[]
    for name,spec in sorted(context['blocked'].items()):
        w=select494(name,spec,json.loads(raws[name]),context['target']) if raws[name] is not None else None
        rows.append(dict(name=name,spec=spec,wheel=w,state=('archive-candidate' if context['target']['os']=='android' else 'signed-build-required') if w else 'no-compatible-wheel'))
    if sum(r['wheel']['size'] for r in rows if r['wheel'])>TOTAL493:raise ValueError('native archive storage limit')
    plan=dict(context=context,rows=rows)
    return dict(state='draft',plan=plan,id=stable493(plan))


def elf494(header,size):
    # Only a 64-bit little-endian ARM64 ELF shared object. This is not a linker test.
    if len(header)<64 or header[:7]!=b'\x7fELF\x02\x01\x01':raise ValueError('not a little-endian ELF64 binary')
    typ,machine,version=struct.unpack_from('<HHI',header,16)
    phoff=struct.unpack_from('<Q',header,32)[0];ehsize,phentsize,phnum=struct.unpack_from('<HHH',header,52)
    if (typ,machine,version)!=(3,183,1) or ehsize!=64 or phentsize!=56 or not 0<phnum<=1024 or phoff<64 or phoff+phentsize*phnum>size:raise ValueError('incompatible ARM64 shared object')
    return phoff,phnum


def dynamic494(f,ph,num,size):
    loads=[];dynamic=None
    for k in range(num):
        typ,flags,offset,va,pa,filesz,memsz,align=struct.unpack_from('<IIQQQQQQ',ph,k*56)
        if offset+filesz>size or (typ==1 and filesz>memsz):raise ValueError('invalid ELF segment')
        if typ==3:raise ValueError('ELF interpreter/executable not allowed')
        if typ==1:loads.append((offset,va,filesz,align))
        if typ==2:
            if dynamic is not None:raise ValueError('duplicate ELF dynamic segment')
            dynamic=(offset,filesz)
    if not loads or not dynamic:raise ValueError('ELF lacks load/dynamic segment')
    offset,length=dynamic
    if length<16 or length>1024*1024 or length%16:raise ValueError('invalid ELF dynamic table')
    f.seek(offset);data=f.read(length);values={};needed=[];end=False
    for k in range(0,len(data),16):
        tag,val=struct.unpack_from('<qQ',data,k)
        if tag==0:end=True;break
        if tag==1:needed.append(val)
        if tag in (5,10):values[tag]=val
    if not end:raise ValueError('unterminated ELF dynamic table')
    names=[]
    if needed:
        addr,sz=values.get(5),values.get(10)
        if addr is None or sz is None or not 0<sz<=4*1024*1024:raise ValueError('invalid ELF dynamic strings')
        match=next((o+addr-v for o,v,n,a in loads if v<=addr and addr+sz<=v+n),None)
        if match is None:raise ValueError('ELF dynamic strings outside load segments')
        f.seek(match);strings=f.read(sz)
        for i in needed:
            if i>=len(strings) or b'\0' not in strings[i:]:raise ValueError('invalid ELF dependency name')
            name=strings[i:].split(b'\0',1)[0].decode('ascii')
            if not re.fullmatch(r'[A-Za-z0-9_.+-]{1,200}',name):raise ValueError('invalid ELF dependency path')
            if name in ('libc.so.6','libm.so.6','libpthread.so.0','libdl.so.2','librt.so.1') or name.startswith('ld-linux'):raise ValueError('glibc dependency is not Android-compatible: '+name)
            names.append(name)
    return dict(needed=sorted(set(names)),page16k_segments=all(a>=16384 for _,_,_,a in loads))


def audit_android494(p,w,t):
    if not plain(p) or p.stat().st_size!=w['size'] or digest(p)!=w['sha256']:raise ValueError('native wheel hash/size mismatch')
    if not any(compatible494(tag,t) for tag in parse_wheel_filename(w['filename'])[3]):raise ValueError('native wheel tag mismatch')
    with zipfile.ZipFile(p) as z:
        infos=z.infolist();seen=set();paths={};meta=[];wm=[];binaries={};total=0
        if not infos or len(infos)>30000:raise ValueError('native wheel entry count')
        for i in infos:
            n=i.orig_filename;bits=parts(n);key=unicodedata.normalize('NFC','/'.join(bits)).casefold();mode=stat.S_IFMT(i.external_attr>>16)
            if n!=i.filename or key in seen or i.flag_bits&1 or mode not in (0,stat.S_IFREG,stat.S_IFDIR) or (mode==stat.S_IFDIR and not i.is_dir()) or (mode==stat.S_IFREG and i.is_dir()) or i.compress_type not in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED):raise ValueError('invalid native wheel entry')
            seen.add(key)
            for j in range(1,len(bits)+1):
                rel='/'.join(bits[:j]);k=unicodedata.normalize('NFC',rel).casefold();kind='dir' if j<len(bits) or i.is_dir() else 'file'
                if k in paths and paths[k]!=(rel,kind):raise ValueError('native wheel path collision')
                paths[k]=(rel,kind)
            low=n.lower()
            if re.search(r'\.(pth|pyc|pyo|exe|dll|pyd|dylib|a)$',low) or bits[0].endswith('.data'):raise ValueError('unsupported native wheel layout: '+n)
            if i.is_dir():
                if i.file_size:raise ValueError('directory payload')
                continue
            total+=i.file_size
            if i.file_size>WHEEL493 or total>TOTAL493:raise ValueError('native wheel expansion limit')
            if len(bits)==2 and bits[0].endswith('.dist-info'):
                if bits[1]=='METADATA':meta.append(i)
                if bits[1]=='WHEEL':wm.append(i)
            with z.open(i) as f:
                header=f.read(64);count=len(header)
                so=bool(re.search(r'\.so(?:\.[0-9]+)*$',low))
                if so:
                    off,num=elf494(header,i.file_size)
                    # Program header bounds and presence of PT_LOAD; audit only.
                    f.seek(off);ph=f.read(num*56);loads=0
                    if len(ph)!=num*56:raise ValueError('truncated ELF program headers')
                    binaries[n]=dynamic494(f,ph,num,i.file_size);f.seek(0);count=0
                elif header.startswith((b'\x7fELF',b'MZ',b'\xcf\xfa\xed\xfe',b'\xfe\xed\xfa\xcf',b'\xca\xfe\xba\xbe')):raise ValueError('unexpected executable binary')
                # Drain to validate archive CRC and actual expanded length.
                while chunk:=f.read(1024*1024):
                    count+=len(chunk)
                    if count>i.file_size:raise ValueError('native wheel expanded size mismatch')
                if count!=i.file_size:raise ValueError('native wheel expanded size mismatch')
        if not binaries or len(meta)!=1 or len(wm)!=1 or any(i.file_size>512*1024 for i in meta+wm):raise ValueError('native wheel metadata/binaries missing')
        msg=BytesParser().parsebytes(z.read(meta[0]));wheel=BytesParser().parsebytes(z.read(wm[0]))
        if canonicalize_name(msg.get('Name',''))!=w['name'] or str(Version(msg.get('Version','')))!=w['version'] or wheel.get('Root-Is-Purelib','').lower()!='false' or meta[0].filename.split('/')[0]!=wm[0].filename.split('/')[0]:raise ValueError('native wheel identity mismatch')
        tags=set().union(*(parse_tag(tag) for tag in wheel.get_all('Tag',[])))
        if tags!=parse_wheel_filename(w['filename'])[3]:raise ValueError('native WHEEL tags mismatch')
        metadata=meta493(dict(requires_dist=msg.get_all('Requires-Dist',[]),provides_extra=msg.get_all('Provides-Extra',[]),requires_python=msg.get('Requires-Python')))
        if not SpecifierSet(metadata['requires_python']).contains(t['python_full_version'],prereleases=True):raise ValueError('native wheel Python version mismatch')
    if digest(p)!=w['sha256']:raise ValueError('native wheel changed during audit')
    return dict(binaries=binaries,metadata=metadata,expanded_bytes=total)


def report494(row):
    return dict(id=row['id'],commit=row['plan']['context']['identity']['commit'],target=row['plan']['context']['target'],rows=row['plan']['rows'],audits=row['audits'],executed=False,runtime_ready=False)


def stage494(req):
    context,store=context494(req);draft=plan494(req)
    if draft.get('state')!='draft' or draft['id']!=req['id'] or draft['plan']!=req['plan']:raise ValueError('native plan changed')
    plan=draft['plan'];pid=draft['id'];name=req['stage']
    if not re.fullmatch(r'\.native-download-[A-Za-z0-9_-]{1,64}',name):raise ValueError('invalid native download stage')
    download=store.parent/name
    if download.is_symlink() or not download.is_dir():raise ValueError('invalid native download directory')
    temp=Path(tempfile.mkdtemp(prefix='.verify-',dir=store));dest=store/pid
    try:
        archives=temp/'archives';archives.mkdir();audits={}
        for r in plan['rows']:
            w=r['wheel']
            if not w or context['target']['os']!='android':continue
            p=download/w['filename'];audits[w['filename']]=audit_android494(p,w,context['target'])
            out=archives/w['filename'];shutil.copyfile(p,out)
            if digest(out)!=w['sha256']:raise ValueError('native archive copy mismatch')
        if sum(a['expanded_bytes'] for a in audits.values())>TOTAL493:raise ValueError('total native expansion limit')
        row=dict(id=pid,plan=plan,audits=audits)
        (temp/'receipt.json').write_text(json.dumps(row,sort_keys=True),encoding='utf8')
        if dest.exists() or dest.is_symlink():
            if dest.is_symlink() or read_json(dest/'receipt.json',8*1024**2)!=row:raise ValueError('native candidate altered')
            verify_archives494(dest,row)
        else:temp.rename(dest)
        fd,path=tempfile.mkstemp(prefix='.ready-',dir=store)
        try:
            with os.fdopen(fd,'w',encoding='utf8') as f:json.dump(dict(id=pid),f);f.flush();os.fsync(f.fileno())
            os.replace(path,store/'ready.json')
        finally:
            if os.path.exists(path):os.unlink(path)
        return report494(row)
    finally:
        if temp.exists():shutil.rmtree(temp)


def verify_archives494(dest,row):
    archives=dest/'archives';expected=row['audits']
    if archives.is_symlink() or not archives.is_dir() or set(p.name for p in archives.iterdir())!=set(expected):raise ValueError('native archive inventory mismatch')
    for r in row['plan']['rows']:
        w=r['wheel']
        if w and row['plan']['context']['target']['os']=='android':
            if w['filename'] not in expected or audit_android494(archives/w['filename'],w,row['plan']['context']['target'])!=expected[w['filename']]:raise ValueError('native archive altered')


def status494(req):
    context,store=context494(req);pointer=store/'ready.json'
    if not pointer.exists() and not pointer.is_symlink():return dict(id=None)
    pid=read_json(pointer,1024)['id']
    if not HEX.fullmatch(pid):raise ValueError('invalid native candidate pointer')
    dest=store/pid
    if dest.is_symlink():raise ValueError('invalid native candidate directory')
    row=read_json(dest/'receipt.json',8*1024**2)
    if row['plan']['context']!=context:return dict(id=None)
    if row['id']!=pid or stable493(row['plan'])!=pid:raise ValueError('native plan altered')
    verify_archives494(dest,row)
    return report494(row)


def dispatch(raw):
    try:
        req=json.loads(raw);op=req['op']
        if op=='mobile_native_plan494':result=plan494(req)
        elif op=='mobile_native_stage494':result=stage494(req)
        elif op=='mobile_native_status494':result=status494(req)
        else:return dispatch493(raw)
        return json.dumps(dict(ok=True,recipe=result),ensure_ascii=False)
    except Exception as e:return json.dumps(dict(ok=False,error=str(e)[:1000]),ensure_ascii=False)
