#!/usr/bin/env python3
"""Build-local subset of ditto for .NET iPhoneOS directory publishing.
Preserves file metadata and internal relative links; thins only verified ARM64
Mach-O slices. Unsupported flags or non-device native images fail closed.
"""
import hashlib, json, os, plistlib, shutil, stat, struct, subprocess, sys, tempfile
from pathlib import Path
ENV_KEY='AVS_IOS_DITTO_PATH'
LOG_KEY='AVS_IOS_DITTO_LOG'
ARM64=0x100000c
FAT={b'\xca\xfe\xba\xbe':('>',False),b'\xca\xfe\xba\xbf':('>',True),b'\xbe\xba\xfe\xca':('<',False),b'\xbf\xba\xfe\xca':('<',True)}
THIN=b'\xcf\xfa\xed\xfe'

def native_header(data):
    if len(data)<32 or data[:4]!=THIN:raise ValueError('Expected little-endian 64-bit Mach-O')
    cpu,sub,kind,n,size,_,_=struct.unpack_from('<7I',data,4)
    if cpu!=ARM64 or sub&0xffffff!=0 or kind not in (2,6,8) or not 0<n<=4096 or not 8<=size<=16*1024**2 or 32+size>len(data):raise ValueError('Not a generic arm64 device image')
    pos=32;platform=[];deps=[];explicit_device=False;version_command=None;minimum_os=None;sdk_version=None
    for _ in range(n):
        if pos+8>32+size:raise ValueError('Invalid load command')
        cmd,k=struct.unpack_from('<II',data,pos)
        if k<8 or k%8 or pos+k>32+size:raise ValueError('Invalid load command size')
        if cmd==0x32:
            if k<24:raise ValueError('Invalid build version')
            platform_id,minimum_os,sdk_version=struct.unpack_from('<3I',data,pos+8)
            platform.append(platform_id);explicit_device=True;version_command='LC_BUILD_VERSION'
        elif cmd==0x25: # older LC_VERSION_MIN_IPHONEOS
            if k!=16:raise ValueError('Invalid minimum version')
            minimum_os,sdk_version=struct.unpack_from('<2I',data,pos+8)
            platform.append(2);version_command='LC_VERSION_MIN_IPHONEOS'
        elif cmd in (0x24,0x2f,0x30):raise ValueError('Non-iPhoneOS minimum version')
        elif cmd in (0xc,0x18|0x80000000,0x1f|0x80000000,0x23|0x80000000,0x20):
            if k<24:raise ValueError('Invalid dylib command')
            off=struct.unpack_from('<I',data,pos+8)[0]
            if not 24<=off<k:raise ValueError('Invalid dylib name')
            name=data[pos+off:pos+k].split(b'\0',1)[0].decode('utf-8');deps.append(name)
        pos+=k
    if pos!=32+size or platform!=[2]:raise ValueError('Mach-O platform is not iPhoneOS device')
    return {'filetype':kind,'dependencies':deps,'explicit_build_version':explicit_device,'version_command':version_command,'minimum_os':minimum_os,'sdk_version':sdk_version}

def arm64_slice(data):
    if data[:4]==THIN:
        native_header(data);return data
    if data[:4] not in FAT:raise ValueError('Unsupported Mach-O format')
    order,wide=FAT[data[:4]];n=struct.unpack_from(order+'I',data,4)[0];fmt=order+('IIQQII' if wide else 'IIIII');width=struct.calcsize(fmt)
    if not 0<n<=128 or 8+n*width>len(data):raise ValueError('Invalid universal binary table')
    slices=[];ranges=[]
    for i in range(n):
        cpu,sub,off,size,align,*_=struct.unpack_from(fmt,data,8+i*width)
        if align>30 or off%(1<<align) or off<8+n*width or not size or off+size>len(data):raise ValueError('Invalid universal slice bounds')
        if any(off<end and off+size>start for start,end in ranges):raise ValueError('Overlapping universal slices')
        ranges.append((off,off+size))
        if cpu==ARM64 and sub&0xffffff==0:slices.append(data[off:off+size])
    if len(slices)!=1:raise ValueError('Expected one generic ARM64 slice')
    native_header(slices[0]);return slices[0]

def native_magic(path):
    with path.open('rb') as f:magic=f.read(4)
    return magic in FAT or magic in (THIN,b'\xfe\xed\xfa\xcf',b'\xce\xfa\xed\xfe',b'\xfe\xed\xfa\xce')

def copy(source,destination,arch):
    source=Path(source).absolute();destination=Path(destination).absolute()
    if source.is_symlink() or not source.exists():raise ValueError('Missing or linked copy root')
    root=source.resolve();dest=destination.resolve()
    if root==dest or dest.is_relative_to(root) or root.is_relative_to(dest):raise ValueError('Overlapping copy roots')
    if any(p.is_symlink() for p in (destination,*destination.parents)):raise ValueError('Linked destination ancestor')
    files=0;thinned=0
    def one(s,d):
        nonlocal files,thinned
        if d.is_symlink():raise ValueError('Linked destination: '+str(d))
        mode=s.lstat().st_mode
        if stat.S_ISLNK(mode):
            target=os.readlink(s)
            if os.path.isabs(target) or not s.resolve(strict=True).is_relative_to(root):raise ValueError('External or dangling source link: '+str(s))
            if d.exists():raise ValueError('Link destination already exists: '+str(d))
            d.symlink_to(target);return
        if stat.S_ISDIR(mode):
            d.mkdir(parents=True,exist_ok=True)
            for child in sorted(s.iterdir()):one(child,d/child.name)
            shutil.copystat(s,d);return
        if not stat.S_ISREG(mode):raise ValueError('Unsupported file type: '+str(s))
        d.parent.mkdir(parents=True,exist_ok=True)
        if d.exists() and not d.is_file():raise ValueError('Non-file destination: '+str(d))
        # Write to a sibling temp and replace; never follow a destination link.
        fd,name=tempfile.mkstemp(prefix='.avs-ditto-',dir=d.parent);os.close(fd);tmp=Path(name)
        try:
            if arch and native_magic(s):
                before=s.read_bytes();after=arm64_slice(before);tmp.write_bytes(after);shutil.copystat(s,tmp);thinned+=int(before!=after)
            else:shutil.copy2(s,tmp)
            os.replace(tmp,d);files+=1
        finally:tmp.unlink(missing_ok=True)
    one(source,destination);return {'files':files,'thinned':thinned}

def cli(args):
    # Xamarin Ditto appends AdditionalArguments after source/destination.
    if len(args)<2:raise ValueError('Expected source and destination')
    source,dest,*flags=args;arch=None
    while flags:
        if flags[:2]==['--arch','arm64'] and arch is None:arch='arm64';flags=flags[2:]
        else:raise ValueError('Unsupported ditto argument: '+repr(flags))
    result=copy(source,dest,arch)
    if os.environ.get(LOG_KEY):
        with Path(os.environ[LOG_KEY]).open('a',encoding='utf-8') as f:f.write(json.dumps({'source':source,'destination':dest,'arch':arch,**result},ensure_ascii=False)+'\n')
    print('[PASS] iOS bundle copy: '+str(result['files'])+' files; '+str(result['thinned'])+' universal binaries thinned',flush=True)

def prepare(work,out):
    work=Path(work);out=Path(out);tool=work/'avs-ditto';shutil.copyfile(__file__,tool);tool.chmod(0o700)
    log=out/'BundleCopy.jsonl';env={ENV_KEY:str(tool),LOG_KEY:str(log)}
    # Real process invocation using the exact executable path that MSBuild will use.
    src=work/'ditto probe source';dst=work/'ditto probe target';src.mkdir();(src/'test 日本語.txt').write_bytes(b'AVS bundle probe');(src/'test 日本語.txt').chmod(0o755)
    subprocess.run([str(tool),str(src),str(dst),'--arch','arm64'],env={**os.environ,**env},check=True)
    if (dst/'test 日本語.txt').read_bytes()!=b'AVS bundle probe' or not (dst/'test 日本語.txt').stat().st_mode&0o111:raise ValueError('Ditto process preflight failed')
    return env

# Known third-party framework bundles copied from platform-specific NuGet assets.
# Their Info.plist can describe a broader platform set than the selected binary.
KNOWN_FRAMEWORKS={'libHarfBuzzSharp','libSkiaSharp'}

def framework_manifest(app,manifest,info,rel,image,normalize):
    old=info.get('CFBundleSupportedPlatforms')
    if old is None or old==['iPhoneOS']:return None
    values=[old] if isinstance(old,str) else old
    # Allow correcting a well-formed stale declaration only on these known
    # native asset frameworks, after a device Mach-O check. Upstream SkiaSharp
    # PR #5649 documents the device + Intel simulator fat framework copying the
    # simulator plist. LLVM LLDB disambiguates legacy LC_VERSION_MIN_IPHONEOS
    # by CPU architecture: ARM is native; ARM64 simulators use LC_BUILD_VERSION.
    # For any other framework only a shared iOS device/simulator declaration
    # containing iPhoneOS can be narrowed. Never rewrite Mach-O load commands.
    wellformed=isinstance(values,list) and bool(values) and all(isinstance(v,str) and v.strip() and len(v)<=128 for v in values)
    known=rel in {f'Frameworks/{n}.framework/{n}' for n in KNOWN_FRAMEWORKS}
    shared=wellformed and 'iPhoneOS' in values and set(values)<= {'iPhoneOS','iPhoneSimulator'}
    legacy_known=(known and image.get('version_command')=='LC_VERSION_MIN_IPHONEOS'
                  and wellformed and set(values)<={'iPhoneOS','iPhoneSimulator'})
    modern=(image['explicit_build_version'] and (shared or (known and wellformed and set(values)<={'iPhoneOS','iPhoneSimulator'})))
    if not normalize or not (modern or legacy_known):
        raise ValueError('Non-device framework manifest: '+rel+'; CFBundleSupportedPlatforms='+repr(old))
    if info.get('CFBundlePackageType') not in (None,'FMWK'):
        raise ValueError('Invalid framework package type: '+rel)
    before=manifest.read_bytes();updated=dict(info);updated['CFBundleSupportedPlatforms']=['iPhoneOS']
    # Platform name is a destination declaration. Do not invent SDK build IDs:
    # drop stale optional build provenance if a contradictory platform is named.
    if 'DTPlatformName' in updated and updated['DTPlatformName']!='iphoneos':
        updated['DTPlatformName']='iphoneos'
        updated.pop('DTPlatformBuild',None)
    sdk=updated.get('DTSDKName')
    if isinstance(sdk,str) and not sdk.lower().startswith('iphoneos'):
        updated.pop('DTSDKName',None);updated.pop('DTSDKBuild',None)
    after=plistlib.dumps(updated,fmt=plistlib.FMT_BINARY if before.startswith(b'bplist00') else plistlib.FMT_XML,sort_keys=False)
    fd,name=tempfile.mkstemp(prefix='.avs-framework-plist-',dir=manifest.parent);os.close(fd);tmp=Path(name)
    try:
        tmp.write_bytes(after);shutil.copystat(manifest,tmp)
        if plistlib.loads(tmp.read_bytes())!=updated:raise ValueError('Framework plist round-trip failed: '+rel)
        os.replace(tmp,manifest)
    finally:tmp.unlink(missing_ok=True)
    with (app/rel).open('rb') as f:binary_sha=hashlib.file_digest(f,'sha256').hexdigest()
    change={'path':manifest.relative_to(app).as_posix(),'binary':rel,'binary_sha256':binary_sha,
            'before_sha256':hashlib.sha256(before).hexdigest(),'after_sha256':hashlib.sha256(after).hexdigest(),
            'old_platforms':old,'new_platforms':['iPhoneOS'],'platform_evidence':image['version_command'],'minimum_os':image['minimum_os'],'sdk_version':image['sdk_version'],'changed_keys':sorted(k for k in info.keys()|updated.keys() if info.get(k)!=updated.get(k))}
    print('[PASS] Device framework metadata normalized: '+rel+' '+repr(old)+' -> iPhoneOS ('+str(image['version_command'])+'; binary unchanged)',flush=True)
    return change

def verify_bundle(app,normalize=False):
    """Check actual native images and bundled @rpath framework references.
    Existing IPA guard still rejects all symlinks. Do not flatten frameworks or
    silently drop native files to get a green build.
    """
    app=Path(app);images={};changes=[]
    for p in sorted(app.rglob('*')):
        if p.is_symlink():raise ValueError('Linked iOS bundle member: '+str(p.relative_to(app)))
        if p.is_file() and native_magic(p):
            images[p.relative_to(app).as_posix()]=native_header(p.read_bytes())
    for framework in sorted(app.rglob('*.framework')):
        if not framework.is_dir():continue
        manifest=framework/'Info.plist'
        if not manifest.is_file() or manifest.stat().st_size>1024**2:raise ValueError('Missing or oversized framework Info.plist: '+str(framework.relative_to(app)))
        info=plistlib.loads(manifest.read_bytes())
        if not isinstance(info,dict):raise ValueError('Invalid framework manifest dictionary: '+str(manifest))
        exe=info.get('CFBundleExecutable')
        if not isinstance(exe,str) or not exe or Path(exe).name!=exe or exe in ('.','..'):raise ValueError('Invalid framework executable declaration')
        rel=(framework/exe).relative_to(app).as_posix()
        if rel not in images or images[rel]['filetype']!=6:raise ValueError('Missing device framework executable: '+rel)
        change=framework_manifest(app,manifest,info,rel,images[rel],normalize)
        if change:changes.append(change)
    for rel,info in images.items():
        for dep in info['dependencies']:
            if dep.startswith('@rpath/') and '.framework/' in dep:
                path=dep[len('@rpath/'):];candidate=app/'Frameworks'/path
                if not candidate.resolve().is_relative_to(app.resolve()) or candidate.relative_to(app).as_posix() not in images:raise ValueError('Missing bundled native framework: '+rel+' -> '+dep)
    return {'status':'PASS','native_images':images,'framework_metadata_changes':changes}

if __name__=='__main__':
    try:cli(sys.argv[1:])
    except (OSError,ValueError,struct.error) as e:print('avs-ditto: '+str(e),file=sys.stderr);sys.exit(1)
