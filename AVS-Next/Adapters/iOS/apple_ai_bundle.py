"""Pinned official Apple inference frameworks and job-scoped AVS C bridges.
No remote executable is run on the build host; device inference is not certified.
"""
import hashlib,json,os,plistlib,re,shutil,stat,struct,subprocess,tempfile,urllib.request,zipfile
from pathlib import Path,PurePosixPath
import ios_ditto as ditto
ENGINES={
 'llama':('llama.cpp','b6500','llama-b6500-xcframework.zip','00e8636fdb02a2cbfec5612d8835b1cc33a1a23242195db331933ce7d4514975'),
 'whisper':('whisper.cpp','v1.7.5','whisper-v1.7.5-xcframework.zip','c7faeb328620d6012e130f3d705c51a6ea6c995605f2df50f6e1ad68c59c6c4a')}
LIMIT=256*1024**2
CPU={'arm64':0x100000c,'x86_64':0x1000007}

def digest(p):
    with Path(p).open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()

def fetch(url,tmp,limit):
    count=0
    with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'AVS-AppleAI-340'}),timeout=90) as response,tmp.open('xb') as output:
        from urllib.parse import urlsplit
        u=urlsplit(response.geturl())
        if u.scheme!='https' or u.hostname not in ('github.com','release-assets.githubusercontent.com','objects.githubusercontent.com','raw.githubusercontent.com'):raise ValueError('Unexpected official artifact redirect')
        while chunk:=response.read(1024**2):
            count+=len(chunk)
            if count>limit:raise ValueError('Official artifact exceeds limit')
            output.write(chunk)
    if not count:raise ValueError('Empty official artifact')

def acquire(name,cache):
    repo,tag,filename,sha=ENGINES[name];cache.mkdir(parents=True,exist_ok=True);archive=cache/filename
    if archive.is_symlink():raise ValueError('Linked cache archive')
    if archive.exists():
        if not archive.is_file() or digest(archive)!=sha:raise ValueError('Corrupted Apple AI cache: '+filename)
    else:
        with tempfile.TemporaryDirectory(dir=cache,prefix='download-') as temp:
            tmp=Path(temp)/'artifact';fetch(f'https://github.com/ggml-org/{repo}/releases/download/{tag}/{filename}',tmp,LIMIT)
            if digest(tmp)!=sha:raise ValueError('Official Apple AI artifact SHA256 mismatch: '+filename)
            os.replace(tmp,archive)
    return archive

def safe_path(name):
    if not name or name.startswith('/') or '\\' in name or ':' in name or any(x in ('','..','.') for x in name.split('/')):raise ValueError('Unsafe XCFramework archive path: '+name)
    return PurePosixPath(name)

def unpack(archive,dest):
    dest.mkdir();links=[];seen=set();total=0
    with zipfile.ZipFile(archive) as z:
        if len(z.infolist())>20000:raise ValueError('XCFramework ZIP entry limit')
        for i in z.infolist():
            name=i.filename.rstrip('/');rel=safe_path(name);p=dest.joinpath(*rel.parts)
            if name.casefold() in seen:raise ValueError('Duplicate XCFramework entry: '+name)
            seen.add(name.casefold());total+=i.file_size
            if total>1024**3:raise ValueError('XCFramework expanded size limit')
            mode=(i.external_attr>>16)&0xf000
            if mode==stat.S_IFLNK:
                if i.file_size>4096:raise ValueError('Invalid link')
                target=z.read(i).decode('utf-8');tp=PurePosixPath(target)
                if tp.is_absolute() or '\\' in target or ':' in target:raise ValueError('Unsafe framework link')
                # Resolve lexical path before creating any links. Do not follow archive-provided ancestors.
                candidate=(p.parent/target).resolve()
                if not candidate.is_relative_to(dest.resolve()):raise ValueError('External framework link')
                links.append((p,target));continue
            if mode not in (0,stat.S_IFREG,stat.S_IFDIR):raise ValueError('Unsupported framework ZIP member')
            if i.is_dir():p.mkdir(parents=True,exist_ok=True);continue
            p.parent.mkdir(parents=True,exist_ok=True)
            with z.open(i) as inp,p.open('xb') as out:shutil.copyfileobj(inp,out)
    # Links are only needed for versioned macOS frameworks. No link is copied into IPA/DMG.
    for p,target in links:
        if p.exists() or p.is_symlink() or any(x.is_symlink() for x in p.parents if x.is_relative_to(dest)):raise ValueError('Conflicting framework link')
        p.parent.mkdir(parents=True,exist_ok=True);p.symlink_to(target)
    for p,_ in links:
        if not p.resolve(strict=True).is_relative_to(dest.resolve()):raise ValueError('External framework link target')

def select(root,name,platform,arch):
    choices=[]
    for p in root.rglob(name+'.xcframework/Info.plist'):
        info=plistlib.loads(p.read_bytes())
        for row in info['AvailableLibraries']:
            if row.get('SupportedPlatform')!=platform or row.get('SupportedPlatformVariant') or arch not in row.get('SupportedArchitectures',[]):continue
            ident=row['LibraryIdentifier'];lib=row['LibraryPath']
            if safe_path(ident).name!=ident or lib!=name+'.framework':raise ValueError('Unexpected XCFramework layout')
            fw=p.parent/ident/lib
            if not fw.resolve(strict=True).is_relative_to(root.resolve()):raise ValueError('Framework outside extraction')
            choices.append(fw)
    if len(choices)!=1:raise ValueError('Expected one official '+platform+' '+arch+' '+name+' slice')
    return choices[0]

def thin(data,arch):
    if data[:4]==ditto.THIN:
        if len(data)<32 or struct.unpack_from('<I',data,4)[0]!=CPU[arch]:raise ValueError('Incorrect Mach-O CPU')
        return data
    if data[:4] not in ditto.FAT:raise ValueError('Expected Mach-O image')
    order,wide=ditto.FAT[data[:4]];n=struct.unpack_from(order+'I',data,4)[0];fmt=order+('IIQQII' if wide else 'IIIII');width=struct.calcsize(fmt)
    if not 0<n<=128 or 8+n*width>len(data):raise ValueError('Invalid universal binary')
    found=[];ranges=[]
    for i in range(n):
        cpu,sub,offset,size,align,*_=struct.unpack_from(fmt,data,8+i*width)
        if align>30 or offset%(1<<align) or offset<8+n*width or size<32 or offset+size>len(data):raise ValueError('Invalid universal image range')
        if any(offset<end and offset+size>begin for begin,end in ranges):raise ValueError('Overlapping universal images')
        ranges.append((offset,offset+size))
        if cpu==CPU[arch]:found.append(data[offset:offset+size])
    if len(found)!=1:raise ValueError('Missing or duplicate target architecture')
    return thin(found[0],arch)

def image(data,platform,arch):
    data=thin(data,arch)
    if platform=='ios':
        info=ditto.native_header(data)
        if info['filetype']!=6 or info['minimum_os'] is None:raise ValueError('Expected iPhoneOS framework dynamic library')
        return data,info
    _,_,kind,n,size,_,_=struct.unpack_from('<7I',data,4)
    if kind!=6 or not 0<n<=4096 or 32+size>len(data):raise ValueError('Invalid Mac dylib')
    pos=32;platforms=[];deps=[];minimum=None
    for _ in range(n):
        if pos+8>32+size:raise ValueError('Invalid Mac load commands')
        cmd,k=struct.unpack_from('<II',data,pos)
        if k<8 or k%8 or pos+k>32+size:raise ValueError('Invalid Mac load command')
        if cmd==0x32 and k>=24:
            plat,minimum,_=struct.unpack_from('<3I',data,pos+8);platforms.append(plat)
        elif cmd==0x24 and k==16:minimum=struct.unpack_from('<I',data,pos+8)[0];platforms.append(1)
        elif cmd in (0x25,0x2f,0x30):raise ValueError('Non-Mac native image')
        elif cmd in (0xc,0x80000018,0x8000001f,0x80000023,0x20):
            if k<24:raise ValueError('Invalid dylib command')
            off=struct.unpack_from('<I',data,pos+8)[0]
            if not 24<=off<k:raise ValueError('Invalid dylib dependency name')
            deps.append(data[pos+off:pos+k].split(b'\0',1)[0].decode())
        pos+=k
    if pos!=32+size or platforms!=[1] or minimum is None:raise ValueError('Expected macOS native image')
    return data,{'dependencies':deps,'minimum_os':minimum,'filetype':kind}

def version(n):return '.'.join(str(i) for i in (n>>16,(n>>8)&255,n&255))

def write_native(p,data):p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data);p.chmod(0o755)

def make_framework(stage,name,data,platform,version_name,info=None):
    fw=stage/(name+'.framework');root=fw if platform=='ios' else fw/'Versions/Current'
    target=root/name;write_native(target,data)
    props=dict(info or {})
    if props.get('CFBundleExecutable',name)!=name:raise ValueError('Framework executable mismatch')
    props.update(CFBundleExecutable=name,CFBundleName=name,CFBundlePackageType='FMWK',CFBundleSupportedPlatforms=['iPhoneOS' if platform=='ios' else 'MacOSX'])
    props.setdefault('CFBundleIdentifier','org.articlevideo.appleai.'+name);props.setdefault('CFBundleVersion','1');props.setdefault('CFBundleShortVersionString','1.0')
    plist=root/'Info.plist' if platform=='ios' else root/'Resources/Info.plist';plist.parent.mkdir(parents=True,exist_ok=True);plist.write_bytes(plistlib.dumps(props))
    return target

def stage_one(name,work,source,stage,platform,arch,compiler,sdk,env,out):
    repo,tag,_,sha=ENGINES[name];cache=Path.home()/'.local/share/avs-apple-local/apple-ai-340';archive=acquire(name,cache)
    if digest(archive)!=sha:raise ValueError('Unverified archive')
    extracted=work/'extract';unpack(archive,extracted);fw=select(extracted,name,platform,arch)
    binary=fw/name;headers=fw/'Headers';manifest=fw/'Info.plist' if platform=='ios' else fw/'Resources/Info.plist'
    if not binary.is_file():binary=fw/'Versions/Current'/name
    if not headers.is_dir():headers=fw/'Versions/Current/Headers'
    if not manifest.is_file():manifest=fw/'Versions/Current/Resources/Info.plist'
    for p in (binary,headers,manifest):
        if not p.resolve(strict=True).is_relative_to(extracted.resolve()):raise ValueError('Untrusted framework input')
    if not (headers/(name+'.h')).is_file():raise ValueError('Missing official API header: '+name)
    data,info=image(binary.read_bytes(),platform,arch);official=make_framework(stage,name,data,platform,tag,plistlib.loads(manifest.read_bytes()))
    # A bridge linked to the exact headers and binary catches upstream API/ABI mismatch before app publication.
    bridge_name='Avs'+name+'340';bridge=work/bridge_name;minimum=max(info['minimum_os'],0x100000 if platform=='ios' else 0x0b0000)
    target=arch+'-apple-'+('ios' if platform=='ios' else 'macos')+version(minimum)
    install='@rpath/'+bridge_name+'.framework/'+bridge_name if platform=='ios' else '@rpath/'+bridge_name+'.dylib'
    target_args=['-arch',arch,'-miphoneos-version-min='+version(minimum)] if platform=='ios' else ['-target',target]
    args=[*compiler,*target_args,'-isysroot',sdk,'-dynamiclib','-std=c11','-O2','-fvisibility=hidden','-Werror=implicit-function-declaration','-I',headers,source/'Common/OsAdapters/Apple'/('Avs'+name.capitalize()+'340.c'),official,'-nodefaultlibs','-lSystem','-Wl,-install_name,'+install,'-Wl,-rpath,@loader_path'+('/..' if platform=='ios' else ''),'-o',bridge]
    if platform=='ios' and env.get('AVS_IOS_COMPILER_RUNTIME'):args.insert(-2,env['AVS_IOS_COMPILER_RUNTIME'])
    result=subprocess.run(list(map(str,args)),cwd=work,env={**os.environ,**env},stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=180)
    (out/(name+'-AppleBridge.log')).write_bytes(result.stdout)
    if result.returncode:raise ValueError('Native '+name+' bridge cross-link failed; see '+name+'-AppleBridge.log')
    bdata,binfo=image(bridge.read_bytes(),platform,arch)
    expected='@rpath/'+name+'.framework/'+('' if platform=='ios' else 'Versions/Current/')+name
    if expected not in binfo['dependencies']:raise ValueError('Bridge does not reference official '+name+' framework')
    for dep in info['dependencies']+binfo['dependencies']:
        if not dep.startswith(('/usr/lib/','/System/Library/Frameworks/')) and dep!=expected:raise ValueError('Unexpected native AI dependency: '+dep)
    if platform=='ios':make_framework(stage,bridge_name,bdata,platform,'1.0')
    else:write_native(stage/(bridge_name+'.dylib'),bdata)
    # Keep upstream license with distribution; fetched at the exact release tag.
    license_path=stage/(name+'-LICENSE.txt');fetch(f'https://raw.githubusercontent.com/ggml-org/{repo}/{tag}/LICENSE',license_path,256*1024)
    if 'MIT License' not in license_path.read_text(encoding='utf-8'):raise ValueError('Expected official MIT license text')
    return {'status':'PACKAGED_NOT_RUNTIME_TESTED','version':tag,'archive_sha256':sha,'minimum_os':version(minimum),'bridge_sha256':digest(bridge),'engine_sha256':digest(official)}

def native386(work,source,stage,platform,arch,compiler,sdk,env,out):
    report={}
    def validate(binary):
        data,info=image(binary.read_bytes(),platform,arch)
        if any(not dep.startswith(('/usr/lib/','/System/Library/Frameworks/')) for dep in info['dependencies']):raise ValueError('Unexpected cross-built dependency: '+str(info['dependencies']))
        return data
    if platform=='ios':
        try:
            binary=work/'AvsAudioUnit386'
            cmd=[*compiler,'-arch',arch,'-miphoneos-version-min=16.0','-isysroot',sdk,'-dynamiclib','-fobjc-arc','-fblocks','-O2','-fvisibility=hidden',source/'Common/OsAdapters/Apple/AvsAudioUnit386.m','-framework','Foundation','-framework','AudioToolbox','-framework','AVFoundation','-framework','CoreMedia','-framework','CoreVideo','-Wl,-install_name,@rpath/AvsAudioUnit386.framework/AvsAudioUnit386','-o',binary]
            if env.get('AVS_IOS_COMPILER_RUNTIME'):cmd.insert(-2,env['AVS_IOS_COMPILER_RUNTIME'])
            result=subprocess.run(list(map(str,cmd)),env={**os.environ,**env},stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=180)
            (out/'AudioUnit386-build.log').write_bytes(result.stdout)
            if result.returncode:raise ValueError('Audio Unit native cross-link failed')
            make_framework(stage,'AvsAudioUnit386',validate(binary),platform,'1.0');report['audio_unit386']={'status':'PACKAGED_NOT_RUNTIME_TESTED','sha256':digest(binary)}
        except Exception as exc:report['audio_unit386']={'status':'STOP','error':str(exc)}
    # Reuse a pinned clean source checkout if explicitly provided; otherwise the existing pinned-fetch builder obtains it.
    try:
        import sys
        build=source/'Common/NativeGeneration383/build_apple384.py';scratch=work/('Diffusion386-'+platform+'-'+arch)
        cmd=[sys.executable,str(build),'--target',platform,'--arch',arch,'--work',str(scratch),'--sdk',str(sdk)]
        if os.environ.get('AVS_APPLE_DIFFUSION_SOURCE386'):cmd+=['--source',os.environ['AVS_APPLE_DIFFUSION_SOURCE386']]
        with (out/'Diffusion386-build.log').open('wb') as log:subprocess.run(cmd,env={**os.environ,**env},stdout=log,stderr=subprocess.STDOUT,timeout=7200,check=True)
        if platform=='ios':
            fw=scratch/'AvsDiffusion383.framework';binary=fw/'AvsDiffusion383';make_framework(stage,'AvsDiffusion383',validate(binary),platform,'1.0',plistlib.loads((fw/'Info.plist').read_bytes()))
        else:
            binary=scratch/'libAvsDiffusion383.dylib';write_native(stage/binary.name,validate(binary))
        report['diffusion386']={'status':'PACKAGED_NOT_RUNTIME_TESTED','sha256':digest(binary)}
    except Exception as exc:report['diffusion386']={'status':'STOP','error':str(exc)}
    for name,value in report.items():print('[Apple native 386] '+name+': '+value['status'],flush=True)
    return report

def prepare(work,source,platform,arch,compiler,sdk,env,out):
    result={};stage=work/'AppleAi340';stage.mkdir()
    for name in ENGINES:
        scratch=work/('AppleAi340-'+name);scratch.mkdir();candidate=scratch/'candidate';candidate.mkdir()
        try:
            r=stage_one(name,scratch,source,candidate,platform,arch,compiler,sdk,env,out)
            for p in candidate.iterdir():
                if (stage/p.name).exists():raise ValueError('Native AI staging collision')
            for p in candidate.iterdir():shutil.move(p,stage/p.name)
            result[name]=r;print('[PASS] Apple '+name+' official framework and AVS bridge linked (runtime untested)',flush=True)
        except Exception as exc:
            result[name]={'status':'STOP','error':str(exc)};print('[WARN] Apple '+name+' not packaged: '+str(exc),flush=True)
    if (source/'Common/StudioAppleVoice342.cs').is_file():
        import apple_voice_bundle as voice
        result['voicevox']=voice.prepare(work,stage,platform,arch,out)
    if platform=='macos' and (source/'Adapters/macOS/MacOpenUtau342.cs').is_file():
        import apple_openutau_bundle as ou
        result['openutau']=ou.prepare(work,source,stage,arch,out)
    if (source/'Common/OsAdapters/Apple/AvsAudioUnit386.m').is_file():
        result.update(native386(work,source,stage,platform,arch,compiler,sdk,env,out))
    (out/'AppleAI-340.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    return stage,result

def attach(stage,dest):
    if any(p.is_symlink() for p in stage.rglob('*')):raise ValueError('Unexpected link in AI staging')
    dest.mkdir(parents=True,exist_ok=True)
    for p in stage.iterdir():
        if (dest/p.name).exists():raise ValueError('Native AI bundle collision: '+p.name)
    for p in stage.iterdir():
        if p.is_dir():shutil.copytree(p,dest/p.name)
        else:shutil.copy2(p,dest/p.name)
    for p in stage.rglob('*'):
        if p.is_symlink() or (p.is_file() and digest(p)!=digest(dest/p.relative_to(stage))):raise ValueError('Native AI bundle integrity mismatch')

def prepare_ios(work,source,repo,env,out):
    sdk=Path(env['DARWIN_BUNDLE'])/'Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk'
    return prepare(work,source,'ios','arm64',[Path(repo)/'dotnet/bin/xcrun','--sdk','iphoneos','clang'],sdk,env,out)

def prepare_mac(work,source,rid,out):
    import ios_linux_bridge as b
    try:
        root,_,_=b.find_sdk();sdk=root/'Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk'
        if not (sdk/'usr/lib/libSystem.tbd').is_file():raise FileNotFoundError('MacOSX SDK missing from verified Darwin SDK')
        clang=shutil.which('clang');linker=shutil.which('ld64.lld')
        if not clang or not linker:raise FileNotFoundError('Mac cross compiler clang/ld64.lld unavailable')
        return prepare(work,source,'macos','arm64' if rid=='osx-arm64' else 'x86_64',[clang,'-fuse-ld=lld'],sdk,{},out)
    except Exception as exc:
        report={name:{'status':'STOP','error':str(exc)} for name in ENGINES};(out/'AppleAI-340.json').write_text(json.dumps(report,indent=2),encoding='utf-8');print('[WARN] Mac AI bridge not packaged: '+str(exc),flush=True);return None,report
