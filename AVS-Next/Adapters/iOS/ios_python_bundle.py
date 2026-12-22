"""Official CPython device runtime, prepared before Flutter device build and bundled before app signing.
Only pinned python.org artifact; no execution of archive scripts or downloaded iOS code on host.
"""
import hashlib,json,os,plistlib,re,shutil,subprocess,tarfile,tempfile,urllib.request
from pathlib import Path
import ios_ditto as ditto
VERSION='3.15.2'
URL='https://www.python.org/ftp/python/3.15.2/python-3.15.2-iOS-XCframework.tar.gz'
SHA='0f9fc7f61ceb8278a69fc7ec6089aad81789a96fa42f31cfe6d2f5f860d20a62'
LIMIT=128*1024**2

def digest(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()

def acquire(cache):
    cache.mkdir(parents=True,exist_ok=True);p=cache/'python-3.15.2-iOS-XCframework.tar.gz'
    if p.is_file() and not p.is_symlink() and digest(p)==SHA:return p
    if p.exists() or p.is_symlink():raise ValueError('Cached CPython archive hash mismatch: '+str(p))
    with tempfile.TemporaryDirectory(dir=cache,prefix='download-') as t:
        tmp=Path(t)/'archive';total=0
        with urllib.request.urlopen(URL,timeout=90) as r,tmp.open('xb') as f:
            if r.geturl()!=URL:raise ValueError('Unexpected CPython redirect')
            while block:=r.read(1024*1024):
                total+=len(block)
                if total>LIMIT:raise ValueError('CPython download size limit')
                f.write(block)
        if digest(tmp)!=SHA:raise ValueError('Official CPython SHA256 mismatch')
        os.replace(tmp,p)
    return p

def unpack(archive,dest):
    if digest(archive)!=SHA:raise ValueError('Unverified CPython archive')
    dest.mkdir()
    with tarfile.open(archive,'r:gz') as z:
        total=0;members=[];seen=set()
        for m in z:
            name=Path(m.name)
            if name.is_absolute() or '..' in name.parts or '\\' in m.name or m.name in seen or not (m.isfile() or m.isdir() or m.issym() or m.islnk()):raise ValueError('Unsafe CPython archive member')
            seen.add(m.name);total+=m.size;members.append(m)
            if total>1024**3 or len(members)>50000:raise ValueError('CPython extraction limit')
        z.extractall(dest,members=members,filter='data')

def select(root):
    # CPython 3.15 release archive includes a testbed as well as the primary
    # XCFramework. Never select a testbed copy or simulator slice.
    root=root.resolve()
    primary=root/'Python.xcframework/Info.plist'
    manifests=[primary] if primary.is_file() else [p for p in root.rglob('Python.xcframework/Info.plist') if not any('testbed' in part.casefold() for part in p.relative_to(root).parts[:-2])]
    choices={}
    for p in manifests:
        if not p.resolve(strict=True).is_relative_to(root):raise ValueError('External Python XCFramework manifest')
        info=plistlib.loads(p.read_bytes())
        for x in info.get('AvailableLibraries',[]):
            if x.get('SupportedPlatform')=='ios' and not x.get('SupportedPlatformVariant') and set(x.get('SupportedArchitectures',[]))=={'arm64'}:
                ident=x['LibraryIdentifier'];name=x['LibraryPath']
                if ident!='ios-arm64' or name!='Python.framework':raise ValueError('Unexpected device XCFramework layout: '+str(x))
                sl=p.parent/ident;fw=sl/name
                if not fw.is_dir() or not fw.resolve(strict=True).is_relative_to(root):raise ValueError('Missing or external Python device framework')
                choices[fw.resolve()]=(sl,fw)
    if len(choices)!=1:raise ValueError('Expected one primary iPhoneOS ARM64 Python.framework; manifests='+str([str(p.relative_to(root)) for p in manifests])+'; device candidates='+str(len(choices)))
    return next(iter(choices.values()))

def library_roots(slice):
    version='python'+'.'.join(VERSION.split('.')[:2])
    common=slice.parent/'lib'/version;device=slice/'lib-arm64'/version;legacy=slice/'lib'/version
    if common.is_dir() or device.is_dir():
        if not (common/'encodings/__init__.py').is_file() or not (device/'lib-dynload').is_dir():raise ValueError('Incomplete split CPython common/ARM64 standard library')
        return [common,device]
    if not (legacy/'encodings/__init__.py').is_file():raise ValueError('CPython standard library missing')
    return [legacy]

def copy_checked(src,dest,root):
    if not src.resolve(strict=True).is_relative_to(root.resolve()) or not src.is_file():raise ValueError('External or invalid Python source: '+str(src))
    dest.parent.mkdir(parents=True,exist_ok=True)
    with src.open('rb') as f,dest.open('xb') as o:shutil.copyfileobj(f,o)

def framework(stage,name,image,info=None,origin=None):
    data=ditto.arm64_slice(image.read_bytes());head=ditto.native_header(data)
    if head['filetype']!=6:raise ValueError('CPython framework requires MH_DYLIB: '+name)
    if head['minimum_os'] is None or head['minimum_os']>0x100000:raise ValueError('CPython requires iOS newer than 16: '+name)
    dest=stage/'Frameworks'/(name+'.framework');dest.mkdir(parents=True)
    target=dest/name;target.write_bytes(data);target.chmod(0o755)
    if info is None:info={'CFBundleIdentifier':'org.articlevideo.python.module-'+name.replace('_','-'),'CFBundleName':name,'CFBundleExecutable':name,'CFBundlePackageType':'FMWK','CFBundleVersion':'1','CFBundleShortVersionString':VERSION,'CFBundleSupportedPlatforms':['iPhoneOS']}
    if info.get('CFBundleSupportedPlatforms') not in (None,['iPhoneOS']) or info.get('CFBundleExecutable')!=name:raise ValueError('Unexpected CPython device framework metadata: '+name)
    info=dict(info);info['CFBundleSupportedPlatforms']=['iPhoneOS']
    (dest/'Info.plist').write_bytes(plistlib.dumps(info))
    if origin:(dest/(name+'.origin')).write_text(origin,encoding='utf-8')
    return target

def stage_python(extracted,stage):
    slice,fw=select(extracted);libs=library_roots(slice)
    xc=slice.parent.resolve();stage.mkdir()
    for p in (fw/'Python',fw/'Info.plist'):
        if not p.resolve(strict=True).is_relative_to(slice.resolve()):raise ValueError('External Python framework link')
    framework(stage,'Python',fw/'Python',plistlib.loads((fw/'Info.plist').read_bytes()))
    std=stage/'python/lib'/libs[0].name;modules=[];files=0;seen={}
    for lib in libs:
      for p in sorted(lib.rglob('*')):
        rel=p.relative_to(lib);parts=rel.parts
        if any(x in ('__pycache__','test','tests','idlelib','tkinter','ensurepip','site-packages') for x in parts):continue
        if p.is_symlink() and p.is_dir():raise ValueError('Linked CPython library directory')
        if not p.is_file():continue
        if not p.resolve(strict=True).is_relative_to(lib.resolve()) or not lib.resolve().is_relative_to(xc):raise ValueError('External library link')
        if rel in seen:
            if digest(p)!=seen[rel]:raise ValueError('Conflicting split CPython resource: '+str(rel))
            continue
        seen[rel]=digest(p)
        if p.suffix=='.so':
            if len(parts)!=2 or parts[0]!='lib-dynload' or (len(libs)==2 and lib!=libs[1]):raise ValueError('Unexpected CPython extension path: '+str(rel))
            name=p.name.split('.')[0]
            if name.startswith('_test'):continue
            if not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*',name):raise ValueError('Invalid extension name')
            marker=(std/rel).with_suffix('.fwork');marker.parent.mkdir(parents=True,exist_ok=True)
            origin=marker.relative_to(stage).as_posix();target=framework(stage,name,p,origin=origin)
            marker.write_text(target.relative_to(stage).as_posix(),encoding='utf-8');modules.append(name)
            # 3.15 release ships module-name.xcprivacy (not ABI-suffixed).
            privacy=[q for q in (p.parent/(name+'.xcprivacy'),p.with_suffix('.xcprivacy')) if q.is_file()]
            if len(privacy)>1 and digest(privacy[0])!=digest(privacy[1]):raise ValueError('Conflicting CPython privacy manifests: '+name)
            if privacy:copy_checked(privacy[0],target.parent/'PrivacyInfo.xcprivacy',lib)
        elif p.suffix.lower() in ('.a','.dylib','.o','.pyc','.pem','.key','.p12','.pfx','.mobileprovision','.xcprivacy'):continue
        elif ditto.native_magic(p):raise ValueError('Unexpected executable in Python resources: '+str(rel))
        else:copy_checked(p,std/rel,lib);files+=1
    if not {'_ssl','_sqlite3','zlib','_struct','binascii'}<=set(modules):raise ValueError('Missing required CPython extension modules: '+str(modules))
    licenses=[x for x in (extracted/'LICENSE',slice.parent/'LICENSE',slice/'LICENSE',fw/'LICENSE',*(lib/'LICENSE.txt' for lib in libs)) if x.is_file()]
    if not licenses:licenses=[p for p in xc.rglob('LICENSE*') if p.is_file() and p.name in ('LICENSE','LICENSE.txt') and 'test' not in p.parts]
    if not licenses:raise ValueError('CPython distribution license missing')
    copy_checked(licenses[0],stage/'python/LICENSE.txt',extracted)
    return slice,fw,{'stdlib_files':files,'extensions':sorted(modules),'archive_sha256':SHA,'version':VERSION,'layout':'split' if len(libs)==2 else 'legacy','selected_slice':slice.relative_to(extracted.resolve()).as_posix()}

def attach(stage,app):
    if (app/'python').exists():raise ValueError('Existing app Python directory')
    frameworks=app/'Frameworks';frameworks.mkdir(exist_ok=True)
    for p in (stage/'Frameworks').iterdir():
        if (frameworks/p.name).exists():raise ValueError('Python framework collision: '+p.name)
    shutil.copytree(stage/'python',app/'python')
    for p in (stage/'Frameworks').iterdir():shutil.copytree(p,frameworks/p.name)
    count=0
    for p in stage.rglob('*'):
        if p.is_file():
            if digest(app/p.relative_to(stage))!=digest(p):raise ValueError('Python bundle copy mismatch: '+str(p))
            count+=1
    print('[PASS] Embedded CPython bundle files verified: '+str(count),flush=True)
    return count
