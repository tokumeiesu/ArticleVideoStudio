"""Opt-in iPhoneOS ARM64 NativeAOT build candidate; no runtime certification.
Uses the actual Foundation patched assemblies and WORLDLINE preparation from 311.
No downloaded executable on device; two frameworks attached before signing.
"""
import argparse, json, pathlib, plistlib, re, shutil, subprocess, sys, tempfile
import mobile_openutau311 as prior
import openutau_aot317 as aot317
import os
ROOT=prior.ROOT
NAMES=('AvsOpenUtau','avs_mobwl')
ABI={'avs_openutau311_abi','avs_openutau311_call','avs_openutau311_cancel'}
RES='AvsOpenUtau312Notices'

def project(tree,native):return aot317.source_project(tree,native,'ios')

def capture(*args):return subprocess.check_output([str(x) for x in args],text=True,timeout=120)
def run(*args):subprocess.run([str(x) for x in args],check=True,timeout=120)

def verify_framework(root,name,*,capture_fn=capture):
    fw=root/'Frameworks'/(name+'.framework');binary=fw/name;info=fw/'Info.plist'
    prior.plain(binary);prior.plain(info);p=plistlib.loads(info.read_bytes())
    if p.get('CFBundleExecutable')!=name or p.get('CFBundleSupportedPlatforms')!=['iPhoneOS'] or p.get('CFBundlePackageType')!='FMWK':raise ValueError('Invalid framework metadata '+name)
    if capture_fn('xcrun','lipo','-archs',binary).split()!=['arm64']:raise ValueError('iPhoneOS ARM64 only')
    v=capture_fn('xcrun','vtool','-show-build',binary);m=re.search(r'(?m)^\s*minos\s+(\d+(?:\.\d+)*)\s*$',v)
    if not re.search(r'(?m)^\s*platform\s+IOS\s*$',v) or not m or tuple(map(int,m[1].split('.')))>(16,0,0):raise ValueError('Invalid device minimum OS')
    h=capture_fn('xcrun','otool','-hv',binary)
    if not re.search(r'\bDYLIB\b',h):raise ValueError('Expected MH_DYLIB')
    id='@rpath/'+name+'.framework/'+name
    if [x.strip() for x in capture_fn('xcrun','otool','-D',binary).splitlines()[1:] if x.strip()]!=[id]:raise ValueError('Framework install name')
    deps={line.strip().split(' (compatibility version',1)[0] for line in capture_fn('xcrun','otool','-L',binary).splitlines()[1:] if line.strip()}
    allowed={id}|({'@rpath/avs_mobwl.framework/avs_mobwl'} if name=='AvsOpenUtau' else set())
    if any(not x.startswith(('/usr/lib/','/System/Library/Frameworks/')) and x not in allowed for x in deps):raise ValueError('Unbundled linked dependency '+str(deps-allowed))
    if name=='AvsOpenUtau' and '@rpath/avs_mobwl.framework/avs_mobwl' not in deps:raise ValueError('Missing direct WORLDLINE dependency')
    exports={x.split()[-1].removeprefix('_') for x in capture_fn('xcrun','nm','-gU',binary).splitlines() if x.split()}
    needed=ABI if name=='AvsOpenUtau' else {'F0','DecodeMgc','DecodeBap','WorldSynthesis','Resample','PhraseSynthNew','PhraseSynthDelete','PhraseSynthAddRequest','PhraseSynthSetCurves','PhraseSynthSynth','AvsMobFreeDouble','AvsMobFreeFloat','AvsMobBapSize'}
    if needed-exports:raise ValueError('Framework missing exports '+str(needed-exports))
    return prior.sha(binary)

def verify(root,*,capture_fn=capture):
    receipt=root/RES/'receipt.json';prior.plain(receipt);r=json.loads(receipt.read_text())
    if r.get('status')!='NATIVE_AOT_CANDIDATE_NOT_RUNTIME_TESTED' or r.get('runtimeVerified') is not False or r.get('coreCommit')!=prior.CORE or r.get('worldlineCommit')!=prior.WORLD:raise ValueError('NativeAOT receipt mismatch')
    files={name:verify_framework(root,name,capture_fn=capture_fn) for name in NAMES}
    if files!=r.get('binaries'):raise ValueError('NativeAOT image hash mismatch')
    for n in ('LICENSE-OPENUTAU.txt','NOTICE-WORLDLINE.txt','publish.log'):
        prior.plain(root/RES/n)
        if not (root/RES/n).is_file() or not (root/RES/n).stat().st_size:raise ValueError('Missing NativeAOT notice/log '+n)
    return r

def construct(prepared,stage,work,archive_cache=None):
    project_dir=work/'project'
    native=prepared/'avs-native/avs_mobwl.framework/avs_mobwl'
    csproj=aot317.write_host_project(prepared,project_dir,native,'ios')
    output=work/'publish';notices=stage/RES;notices.mkdir(parents=True)
    dotnet=shutil.which('dotnet')
    if not dotnet:raise RuntimeError('.NET 10 SDK missing')
    aot317.compile_entry(dotnet,csproj,work.parent/'openutau317-ios-managed.log',dict(os.environ),probe=True)
    legacy=prior.load('ios_legacy318',prior.IOS/'Prepare-OpenUtauIos384.py')
    legacy.auto_prepare(prepared,work/'cache',archive_cache=archive_cache,source_only=True,prepared_source=True)
    logfile=work.parent/'openutau317-ios-publish.log'
    try:
        with logfile.open('wb') as log:
            subprocess.run([dotnet,'publish',str(csproj),'-c','Release','-r','ios-arm64','-o',str(output)],cwd=project_dir,stdout=log,stderr=subprocess.STDOUT,check=True,timeout=3600)
    except (subprocess.CalledProcessError,subprocess.TimeoutExpired) as e:
        with logfile.open('rb') as f:
            f.seek(max(0,logfile.stat().st_size-16384));tail=f.read().decode('utf8',errors='replace')
        raise RuntimeError('NativeAOT publish failed:\n'+tail) from e
    shutil.copy2(logfile,notices/'publish.log')
    binary=output/'AvsOpenUtau.dylib'
    if not binary.is_file():raise ValueError('Missing NativeAOT dylib')
    fw=stage/'Frameworks/AvsOpenUtau.framework';fw.mkdir(parents=True);image=fw/'AvsOpenUtau';shutil.copy2(binary,image)
    run('xcrun','install_name_tool','-id','@rpath/AvsOpenUtau.framework/AvsOpenUtau',image)
    # Do not assume the runtime pack emitted the same RPATH on every SDK.
    load=capture('xcrun','otool','-l',image)
    if not re.search(r'(?m)^\s*path\s+@loader_path/\.\.\s+\(offset',load):run('xcrun','install_name_tool','-add_rpath','@loader_path/..',image)
    (fw/'Info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier':'org.articlevideo.openutau312','CFBundleExecutable':'AvsOpenUtau','CFBundleName':'AvsOpenUtau','CFBundlePackageType':'FMWK','CFBundleVersion':'312','CFBundleShortVersionString':'1.0','CFBundleSupportedPlatforms':['iPhoneOS'],'MinimumOSVersion':'16.0'}))
    shutil.copytree(prepared/'avs-native/avs_mobwl.framework',stage/'Frameworks/avs_mobwl.framework')
    shutil.copy2(prepared/'NOTICE-WORLDLINE.txt',notices/'NOTICE-WORLDLINE.txt');shutil.copy2(prepared/'LICENSE.txt',notices/'LICENSE-OPENUTAU.txt')
    hashes={n:verify_framework(stage,n) for n in NAMES}
    (notices/'receipt.json').write_text(json.dumps({'status':'NATIVE_AOT_CANDIDATE_NOT_RUNTIME_TESTED','runtimeVerified':False,'coreCommit':prior.CORE,'worldlineCommit':prior.WORLD,'binaries':hashes},indent=2)+'\n')

def prepare(dest,archive_cache=None):
    if sys.platform!='darwin':raise RuntimeError('NativeAOT iOS candidate requires macOS/Xcode')
    dest=dest.absolute();dest.parent.mkdir(parents=True,exist_ok=True);prior.plain(dest.parent)
    if dest.exists() or dest.is_symlink():return verify(dest)
    with tempfile.TemporaryDirectory(prefix='avs-aot312-',dir=dest.parent) as td:
        work=pathlib.Path(td);prepared=work/'prepared';stage=work/'candidate';stage.mkdir()
        aot317.prepare_managed_source(prepared,'ios')
        construct(prepared,stage,work,archive_cache=archive_cache);verify(stage)
        if dest.exists() or dest.is_symlink():raise ValueError('NativeAOT output collision')
        stage.rename(dest)
    return verify(dest)

def verify_attached(stage,bundle,*,capture_fn=None):
    # Before signing, the packaged images, metadata and notices must be exactly
    # the admitted build candidate, not merely internally consistent receipts.
    kwargs={} if capture_fn is None else {'capture_fn':capture_fn}
    expected=verify(stage,**kwargs);actual=verify(bundle,**kwargs)
    if actual!=expected:raise ValueError('iOS OpenUtau candidate receipt drift')
    for rel in [*(f'Frameworks/{n}.framework/{f}' for n in NAMES for f in (n,'Info.plist')),*(f'{RES}/{n}' for n in ('receipt.json','LICENSE-OPENUTAU.txt','NOTICE-WORLDLINE.txt','publish.log'))]:
        if prior.sha(stage/rel)!=prior.sha(bundle/rel):raise ValueError('iOS OpenUtau attached file drift: '+rel)
    return expected

def attach(stage,bundle):
    verify(stage);pairs=[(stage/'Frameworks'/(n+'.framework'),bundle/'Frameworks'/(n+'.framework')) for n in NAMES]+[(stage/RES,bundle/RES)]
    if any(d.exists() or d.is_symlink() for _,d in pairs):raise ValueError('OpenUtau framework collision')
    copied=[]
    try:
        for src,dest in pairs:
            copied.append(dest);shutil.copytree(src,dest)
        return verify_attached(stage,bundle)
    except BaseException:
        for d in reversed(copied):shutil.rmtree(d,ignore_errors=True)
        raise

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('destination',type=pathlib.Path);a=p.parse_args();print(json.dumps(prepare(a.destination),indent=2))
