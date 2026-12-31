"""Official VOICEVOX 0.16.4 native assets for iPhoneOS/macOS, only build-time acquisition.
GitHub release metadata supplies archive digests. The three fixed March 2025 ONNX assets may predate GitHub digests; exact official HTTPS asset identity/length and a first-use local SHA receipt are then required. Incompatible images stop speech, not the app build.
"""
import hashlib,json,os,plistlib,re,shutil,tarfile,tempfile,urllib.request,zipfile
from pathlib import Path,PurePosixPath
import apple_ai_bundle as ai
CORE='VOICEVOX/voicevox_core';ORT='VOICEVOX/onnxruntime-builder';TAG='0.16.4';ORT_TAG='voicevox_onnxruntime-1.17.3'
DICT_SHA='fe6ba0e43542cef98339abdffd903e062008ea170b04e7e2a35da805902f382a'
SIZES={'COPYING':5865,'char.bin':262496,'left-id.def':77672,'matrix.bin':3792262,'pos-id.def':1923,'rewrite.def':7457,'right-id.def':77672,'sys.dic':103073776,'unk.dic':5690}
LIMIT=256*1024**2

def release_asset(repo,tag,name,read=None):
    url=f'https://api.github.com/repos/{repo}/releases/tags/{tag}'
    if read is None:
        with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'AVS-AppleVoice-342','Accept':'application/vnd.github+json'}),timeout=60) as r:
            if r.geturl()!=url:raise ValueError('Unexpected API redirect')
            raw=r.read(2*1024**2+1)
    else:raw=read(url)
    if len(raw)>2*1024**2:raise ValueError('Release metadata size')
    data=json.loads(raw);expected=f'https://github.com/{repo}/releases/download/{tag}/{name}'
    if data.get('tag_name')!=tag or data.get('draft') or data.get('prerelease'):raise ValueError('Unexpected official release')
    rows=[a for a in data.get('assets',[]) if a.get('name')==name and a.get('browser_download_url')==expected]
    if len(rows)!=1:raise ValueError('Expected one official asset '+name)
    a=rows[0];sha=a.get('digest') or '';size=a.get('size',0)
    if not isinstance(size,int) or not 0<size<=LIMIT:raise ValueError('Official asset length unavailable: '+name)
    if re.fullmatch(r'sha256:[0-9a-f]{64}',sha):return expected,sha[7:],size
    legacy={'voicevox_onnxruntime-ios-xcframework-1.17.3.zip','voicevox_onnxruntime-osx-arm64-1.17.3.tgz','voicevox_onnxruntime-osx-x86_64-1.17.3.tgz'}
    if not sha and repo==ORT and tag==ORT_TAG and name in legacy and isinstance(a.get('id'),int) and a['id']>0:
        print('[WARN] Fixed official legacy ONNX asset has no published SHA256; HTTPS identity/size and local first-use hash: '+name,flush=True)
        return expected,'',size
    raise ValueError('Official asset digest unavailable: '+name)

def acquire(cache,url,sha,size=None):
    cache.mkdir(parents=True,exist_ok=True)
    if not sha:
        allowed={f'https://github.com/{ORT}/releases/download/{ORT_TAG}/voicevox_onnxruntime-{suffix}' for suffix in ('ios-xcframework-1.17.3.zip','osx-arm64-1.17.3.tgz','osx-x86_64-1.17.3.tgz')}
        if url not in allowed or not isinstance(size,int) or size<=0:raise ValueError('Unapproved digest-less asset')
    p=cache/((sha or 'official-legacy-'+str(size))+'-'+url.rsplit('/',1)[-1]);receipt=p.with_name(p.name+'.sha256')
    if p.is_symlink() or receipt.is_symlink():raise ValueError('Linked cache')
    if p.exists():
        if not p.is_file() or size is not None and p.stat().st_size!=size:raise ValueError('Corrupt cached VOICEVOX asset')
        expected=sha or (receipt.read_text().strip() if receipt.is_file() else '')
        if not re.fullmatch(r'[0-9a-f]{64}',expected) or ai.digest(p)!=expected:raise ValueError('Corrupt cached VOICEVOX asset')
        return p
    if receipt.exists():raise ValueError('Orphaned cache receipt')
    with tempfile.TemporaryDirectory(dir=cache) as t:
        f=Path(t)/'download';ai.fetch(url,f,LIMIT);actual=ai.digest(f)
        if (sha and actual!=sha) or size is not None and f.stat().st_size!=size:raise ValueError('VOICEVOX download hash/length mismatch')
        if not sha:
            temp=Path(t)/'receipt';temp.write_text(actual+'\n');os.replace(temp,receipt)
        os.replace(f,p)
    return p

def dictionary(archive,dest):
    if ai.digest(archive)!=DICT_SHA:raise ValueError('Dictionary SHA mismatch')
    dest.mkdir(parents=True);seen=set()
    with tarfile.open(archive,'r:gz') as t:
        for m in t:
            name=m.name.removeprefix('./');parts=PurePosixPath(name).parts
            if m.isdir() and parts==('open_jtalk_dic_utf_8-1.11',):continue
            if not m.isfile() or len(parts)!=2 or parts[0]!='open_jtalk_dic_utf_8-1.11' or parts[1] not in SIZES or parts[1] in seen or m.size!=SIZES[parts[1]]:raise ValueError('Unexpected dictionary entry '+name)
            with t.extractfile(m) as f,(dest/parts[1]).open('xb') as out:shutil.copyfileobj(f,out)
            seen.add(parts[1])
    if seen!=set(SIZES):raise ValueError('Incomplete dictionary')

def tar_files(archive):
    with tarfile.open(archive,'r:gz') as t:
        total=0;count=0
        for m in t:
            count+=1
            if count>2000:raise ValueError('Archive count limit')
            if not m.isfile():continue
            total+=m.size
            if total>512*1024**2 or m.size>LIMIT:raise ValueError('Archive expansion limit')
            with t.extractfile(m) as f:yield PurePosixPath(m.name).name,f.read()

def zip_files(archive):
    with zipfile.ZipFile(archive) as z:
        if len(z.infolist())>20000 or sum(x.file_size for x in z.infolist())>512*1024**2:raise ValueError('Archive expansion limit')
        for m in z.infolist():
            if not m.is_dir() and (m.external_attr>>16)&0xf000 in (0,0x8000):yield PurePosixPath(m.filename).name,z.read(m)

def extract_mac(archive,name,arch,stage,reader):
    # Prefer real unversioned binary, otherwise require a unique versioned image, not a symlink.
    candidates=[]
    for n,b in reader(archive):
        if n==name or re.fullmatch(re.escape(name[:-6])+r'(?:\.[0-9]+)+\.dylib',n):
            image,info=ai.image(b,'macos',arch);candidates.append((n,image,info))
    if not candidates or len({hashlib.sha256(b).hexdigest() for _,b,_ in candidates})!=1:raise ValueError('No unique macOS dylib '+name)
    _,b,info=candidates[0]
    if any(not dep.startswith(('/usr/lib/','/System/Library/Frameworks/')) for dep in info['dependencies']):raise ValueError('Unresolved macOS VOICEVOX dependency: '+str(info['dependencies']))
    ai.write_native(stage/name,b)
    return info

def ios_framework(archive,name,work,stage):
    root=work/name;ai.unpack(archive,root);fw=ai.select(root,name,'ios','arm64');info=plistlib.loads((fw/'Info.plist').read_bytes())
    if info.get('CFBundleExecutable')!=name:raise ValueError('Unexpected framework executable')
    image,head=ai.image((fw/name).read_bytes(),'ios','arm64')
    if head['minimum_os']>0x100000:raise ValueError('VOICEVOX requires newer than iOS 16')
    ai.make_framework(stage,name,image,'ios',TAG,info)
    # Retain the upstream privacy manifest when present.
    for privacy in fw.rglob('PrivacyInfo.xcprivacy'):
        if privacy.is_symlink() or not privacy.is_file() or not privacy.resolve().is_relative_to(fw.resolve()):raise ValueError('Invalid privacy manifest')
        plistlib.loads(privacy.read_bytes())
        dst=stage/(name+'.framework')/privacy.relative_to(fw);dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(privacy,dst)
    return head

CORE_LICENSE_COMMIT="43c1ed92f9c0f359963f7d554f0422746ef056f0"
CORE_LICENSE_API=f'https://api.github.com/repos/{CORE}/contents/LICENSE?ref={CORE_LICENSE_COMMIT}'

def core_source_notice(dest,read=None):
    # Official fixed release source, not a generic license template. Verify the Git blob identity.
    import base64
    if read is None:
        with urllib.request.urlopen(urllib.request.Request(CORE_LICENSE_API,headers={'User-Agent':'AVS-AppleVoice-346','Accept':'application/vnd.github+json'}),timeout=60) as response:
            if response.geturl()!=CORE_LICENSE_API:raise ValueError('Unexpected license API redirect')
            raw=response.read(65537)
    else:raw=read(CORE_LICENSE_API)
    if len(raw)>65536:raise ValueError('CORE license response limit')
    row=json.loads(raw)
    if row.get('type')!='file' or row.get('path')!='LICENSE' or row.get('encoding')!='base64':raise ValueError('Unexpected CORE license metadata')
    b=base64.b64decode(''.join(row['content'].split()),validate=True)
    if not 100<=len(b)<=65536 or row.get('size')!=len(b) or hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()!=row.get('sha'):raise ValueError('CORE license blob mismatch')
    if b'Permission is hereby granted' not in b or b'Copyright' not in b:raise ValueError('Unexpected CORE license text')
    dest.mkdir(parents=True,exist_ok=True);(dest/'core-source-LICENSE').write_bytes(b)
    receipt={'source':CORE_LICENSE_API,'git_blob':row['sha'],'sha256':hashlib.sha256(b).hexdigest(),'scope':'CORE source license; third-party redistribution audit not certified'}
    (dest/'core-source-LICENSE.json').write_text(json.dumps(receipt,indent=2),encoding='utf-8')
    print('[PASS] CORE tagged source LICENSE retrieved; redistribution audit remains separate',flush=True)
    return receipt

IOS_ORT_SOURCE_NOTICES={
    'ONNXRuntime-LICENSE.txt':'2f07c72751aed99790b8a4869cf2311df85a860b22ded05fa22803587a48922c',
    'ONNXRuntime-ThirdPartyNotices.txt':'4f9e2bb7b4b407d710a68168615bbc6f70e3d7cc8ba9410fb6c65d92fa71accf',
    'VoicevoxBuilder-LICENSE.txt':'d9c42c378932dfa3edbe387f2b864e6c4b7ee2a74e155fb82c53849e6adc578b',
}

def ios_ort_source_notices(dest, source=None):
    if source is None:source=Path(__file__).resolve().parent/'VoiceOrtNotices'
    verified={}
    for name,expected in IOS_ORT_SOURCE_NOTICES.items():
        p=source/name
        if p.is_symlink() or not p.is_file() or not 100<=p.stat().st_size<=4*1024**2:
            raise ValueError('Missing or invalid fixed iOS ORT notice: '+name)
        b=p.read_bytes()
        if hashlib.sha256(b).hexdigest()!=expected:raise ValueError('iOS ORT notice SHA256 mismatch: '+name)
        verified[name]=b
    dest.mkdir(parents=True,exist_ok=True)
    for name,b in verified.items():(dest/('ort-source-'+name)).write_bytes(b)
    print('[PASS] iOS ONNX Runtime 1.17.3 pinned source and third-party notices staged',flush=True)

def notices(archive,reader,dest,prefix,*,fixed_ios_ort=False):
    dest.mkdir(parents=True,exist_ok=True);count=0
    for n,b in reader(archive):
        if any(x in n.casefold() for x in ('license','notice','copying','copyright','third_party','readme')) and 0<len(b)<=4*1024**2:
            if '/' in n or '\\' in n or ':' in n:raise ValueError('Unsafe notice name')
            (dest/f'{prefix}-{count}-{n}').write_bytes(b);count+=1
    if count==0:
        if prefix=='core':return core_source_notice(dest)
        if prefix=='ort' and fixed_ios_ort:return ios_ort_source_notices(dest)
        raise ValueError('Upstream notice text missing: '+prefix)
    return None

def prepare(work,stage,platform,arch,out,cache=None):
    if platform=='ios':core_name='voicevox_core-ios-xcframework-cpu-0.16.4.zip';ort_name='voicevox_onnxruntime-ios-xcframework-1.17.3.zip'
    else:
        core_name='voicevox_core-osx-'+('arm64' if arch=='arm64' else 'x64')+'-0.16.4.zip';ort_name='voicevox_onnxruntime-osx-'+('arm64' if arch=='arm64' else 'x86_64')+'-1.17.3.tgz'
    cache=Path(cache) if cache is not None else Path.home()/'.local/share/avs-apple-local/apple-voice-342';candidate=work/'AppleVoice342';candidate.mkdir()
    try:
        core_info=release_asset(CORE,TAG,core_name);ort_info=release_asset(ORT,ORT_TAG,ort_name)
        core=acquire(cache,*core_info);ort=acquire(cache,*ort_info)
        if platform=='ios':
            ch=ios_framework(core,'voicevox_core',candidate, candidate/'bundle');oh=ios_framework(ort,'voicevox_onnxruntime',candidate,candidate/'bundle')
            allowed='@rpath/voicevox_onnxruntime.framework/voicevox_onnxruntime'
            if allowed not in ch['dependencies'] or any(not d.startswith(('/usr/lib/','/System/Library/Frameworks/')) and d!=allowed for d in ch['dependencies']+oh['dependencies']):raise ValueError('Unresolved iOS VOICEVOX dependencies: '+str(ch['dependencies']+oh['dependencies']))
        else:
            (candidate/'bundle').mkdir();extract_mac(core,'libvoicevox_core.dylib',arch,candidate/'bundle',zip_files);extract_mac(ort,'libvoicevox_onnxruntime.dylib',arch,candidate/'bundle',tar_files)
        resources=candidate/'bundle/AvsVoice342Resources';d=acquire(cache,'https://github.com/r9y9/open_jtalk/releases/download/v1.11.1/open_jtalk_dic_utf_8-1.11.tar.gz',DICT_SHA);dictionary(d,resources/'dictionary')
        notices(core,zip_files,resources/'notices','core');notices(ort,zip_files if platform=='ios' else tar_files,resources/'notices','ort',fixed_ios_ort=platform=='ios')
        result={'status':'PACKAGED_NOT_RUNTIME_TESTED','core':TAG,'ort':ORT_TAG,'core_sha256':ai.digest(core),'ort_sha256':ai.digest(ort),'ort_upstream_digest':bool(ort_info[1]),'dictionary_sha256':DICT_SHA,'platform':platform,'arch':arch}
        (resources/'receipt.json').write_text(json.dumps(result,indent=2));bundle=candidate/'bundle'
        for p in bundle.iterdir():
            if (stage/p.name).exists():raise ValueError('VOICEVOX collision: '+p.name)
        moved=[]
        try:
            for p in bundle.iterdir():shutil.move(p,stage/p.name);moved.append(stage/p.name)
        except Exception:
            for p in moved:shutil.rmtree(p) if p.is_dir() else p.unlink()
            raise
        print('[PASS] Official Apple VOICEVOX CPU staged (runtime untested)',flush=True)
    except Exception as e:
        result={'status':'STOP','error':str(e)};print('[WARN] Apple VOICEVOX not packaged: '+str(e),flush=True)
    (out/'AppleVoice-342.json').write_text(json.dumps(result,indent=2),encoding='utf-8');return result
