"""Resolve pinned CocoaPods binary dependencies for the iPhoneOS link stage."""
import hashlib, json, os, plistlib, shutil, stat, sys, tempfile, urllib.request, urllib.error, urllib.parse, zipfile, tarfile
from pathlib import Path, PurePosixPath
PODS=('MediaPipeTasksCommon','MediaPipeTasksVision')
VERSION='0.10.21'
PODSPEC_SHA={
    'MediaPipeTasksCommon':'7d38da8d508b52e54124cd32634db43287dfa16ce34e9cde34e11b8c978c406c',
    'MediaPipeTasksVision':'019015a02292a2cea46b6954ee9a4fc5714ad1488992f5079a7f8326dc5fd048',
}
GRAPH_SHA='c54bebf7cef406592d75029acbb49c34c1fad9fed1510b1c4eafbaad8ca9b51e'
MAX_TOTAL=2*1024**3
def pod_spec(pod,work,fetcher=None):
    fetcher=fetcher or fetch
    digest=hashlib.md5(pod.encode()).hexdigest()
    suffix='/'.join(('Specs',*digest[:3],pod,VERSION,pod+'.podspec.json'))
    failures=[]
    for base in ('https://cdn.cocoapods.org/', 'https://raw.githubusercontent.com/CocoaPods/Specs/master/'):
        dest=work/'spec.json'
        try:
            fetcher(base+suffix,dest)
            spec=json.loads(dest.read_text(encoding='utf8'))
            stable=json.dumps(spec,sort_keys=True,separators=(',',':')).encode()
            if spec.get('name')!=pod or spec.get('version')!=VERSION or hashlib.sha256(stable).hexdigest()!=PODSPEC_SHA[pod]:
                raise ValueError('Pinned CocoaPods spec mismatch: '+pod)
            print('[PASS] Pinned CocoaPods spec '+pod+' from '+urllib.parse.urlparse(base).netloc,flush=True)
            return spec
        except (urllib.error.HTTPError,urllib.error.URLError,TimeoutError) as e:
            failures.append(str(e))
        finally:dest.unlink(missing_ok=True)
    raise ValueError('Could not fetch the pinned CocoaPods spec '+pod+': '+'; '.join(failures))

def sha(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def fetch(url,dest):
    if urllib.parse.urlparse(url).scheme!='https':raise ValueError('HTTPS required')
    with urllib.request.urlopen(url,timeout=120) as r, dest.open('wb') as f:
        if urllib.parse.urlparse(r.geturl()).scheme!='https':raise ValueError('Insecure redirect')
        shutil.copyfileobj(r,f)
def extract(z,dest):
    if tarfile.is_tarfile(z):
        with tarfile.open(z,'r:*') as archive:
            total=0;seen=set();count=0
            for item in archive:
                p=PurePosixPath(item.name)
                if p.is_absolute() or '..' in p.parts or '\\\\' in item.name or ':' in item.name or not (item.isfile() or item.isdir()):
                    raise ValueError('Unsafe tar archive member: '+item.name)
                if str(p).casefold() in seen:raise ValueError('Duplicate tar archive member')
                total+=item.size;count+=1
                if total>MAX_TOTAL or count>100000:raise ValueError('MediaPipe archive cap exceeded')
                seen.add(str(p).casefold())
                target=dest.joinpath(*p.parts)
                if item.isdir():target.mkdir(parents=True,exist_ok=True)
                else:
                    target.parent.mkdir(parents=True,exist_ok=True)
                    with archive.extractfile(item) as src,target.open('xb') as out:shutil.copyfileobj(src,out)
        return
    seen=set()

    with zipfile.ZipFile(z) as archive:
        if len(archive.infolist())>100000 or sum(i.file_size for i in archive.infolist())>MAX_TOTAL:raise ValueError('MediaPipe archive cap exceeded')
        for i in archive.infolist():
            p=PurePosixPath(i.filename)
            if p.is_absolute() or '..' in p.parts or '\\' in i.filename or ':' in i.filename or stat.S_ISLNK(i.external_attr>>16):raise ValueError('Unsafe archive member: '+i.filename)
            if str(p).casefold() in seen:raise ValueError('Duplicate archive member')
            seen.add(str(p).casefold());q=dest.joinpath(*p.parts)
            if i.is_dir():q.mkdir(parents=True,exist_ok=True)
            else:
                q.parent.mkdir(parents=True,exist_ok=True)
                with archive.open(i) as src,q.open('xb') as dst:shutil.copyfileobj(src,dst)
def device_slice(info):
    matches=[x for x in info['AvailableLibraries'] if x.get('SupportedPlatform')=='ios' and not x.get('SupportedPlatformVariant') and 'arm64' in x.get('SupportedArchitectures',[])]
    if len(matches)!=1:raise ValueError('Expected exactly one iPhoneOS arm64 slice')
    return matches[0]
def child(root,rel):
    p=(root/rel).resolve()
    if not p.is_relative_to(root.resolve()):raise ValueError('Invalid library path')
    return p
def resolve(work):
    tracker=work/'ios/avs_niji_ios705'; out=work/'ios/mediapipe';out.mkdir(parents=True,exist_ok=True)
    report={'status':'STOP','version':VERSION,'pods':{},'framework_search_paths':[],'link_args':[],'runtimeVerified':False,'appLinked':False}
    try:
        if not tracker.is_dir():
            if json.loads((work/'ios/apple-cross729.json').read_text()).get('trackerStaged') is False:
                report['status']='DISABLED';return
            raise ValueError('Missing staged tracker')
        spec_text=(tracker/'ios/avs_niji_ios705.podspec').read_text()
        for pod in PODS:
            if f"s.dependency '{pod}', '{VERSION}'" not in spec_text:raise ValueError('Tracker dependency pin changed: '+pod)
            folder=out/pod;folder.mkdir(exist_ok=True)
            with tempfile.TemporaryDirectory(dir=folder) as tmp:
                tmp=Path(tmp);spec=pod_spec(pod,tmp)
                source=spec['source'];archive=tmp/'source.bin';fetch(source['http'],archive);digest=sha(archive)
                if source.get('sha256') and digest.lower()!=source['sha256'].lower():raise ValueError('Pod checksum mismatch')
                tree=tmp/'tree';tree.mkdir();extract(archive,tree)
                if pod=='MediaPipeTasksCommon':
                    graph=tree/'frameworks/graph_libraries/libMediaPipeTasksCommon_device_graph.a'
                    if sha(graph)!=GRAPH_SHA:raise ValueError('MediaPipe device graph mismatch')
                    shutil.copyfile(graph,folder/graph.name)
                frameworks=[]
                for xc in sorted(tree.rglob('*.xcframework')):
                    item=device_slice(plistlib.loads((xc/'Info.plist').read_bytes())); lib=child(child(xc,item['LibraryIdentifier']),item['LibraryPath'])
                    if not lib.is_dir() or lib.suffix!='.framework':raise ValueError('Unsupported XCFramework library: '+str(lib))
                    binary=lib/lib.stem
                    if not binary.is_file() or not (lib/'Modules/module.modulemap').is_file() or (pod!='MediaPipeTasksCommon' and not (lib/'Headers').is_dir()):raise ValueError('Incomplete framework: '+str(lib))
                    dest=folder/lib.name
                    if dest.exists():shutil.rmtree(dest)
                    shutil.copytree(lib,dest);frameworks.append({'path':str(dest.relative_to(work)),'binary_sha256':sha(dest/lib.stem)})
                    report['link_args']+=['-framework',lib.stem]
                if not frameworks:raise ValueError('No XCFramework found: '+pod)
                report['framework_search_paths'].append(str(folder.relative_to(work)))
                for key,flag in [('frameworks','-framework'),('libraries','-l')]:
                    values=spec.get(key,[]);values=[values] if isinstance(values,str) else values
                    for v in values:report['link_args']+=([flag,v] if flag=='-framework' else [flag+v])
                report['pods'][pod]={'source':source['http'],'sha256':digest,'upstream_sha256':source.get('sha256'),'frameworks':frameworks,'podspec':spec}
        report['status']='DEPENDENCIES_STAGED'
    except Exception as e:report['error']=str(e);raise
    finally:(out/'dependencies.json').write_text(json.dumps(report,indent=2),encoding='utf8')
if __name__=='__main__':resolve(Path(sys.argv[1]).resolve())
