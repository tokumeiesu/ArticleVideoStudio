"""Prepare a build-time iOS OpenUtau candidate using the pinned Android Core source contract.
The input WORLDLINE dylib must be built for iPhoneOS arm64 with the legacy ABI.
No NativeAOT or device certification is implied by this preparation.
"""
import argparse, hashlib, importlib.util, io, json, pathlib, plistlib, re, shutil, subprocess, tarfile, tempfile, xml.etree.ElementTree as ET
HERE=pathlib.Path(__file__).resolve().parent
SUPPORT=HERE.parent.parent/'Android'/'BuildSupport'
spec=importlib.util.spec_from_file_location('mobile',SUPPORT/'Prepare-OpenUtauMobile-E10d2g.py');mobile=importlib.util.module_from_spec(spec);spec.loader.exec_module(mobile)
SYMBOLS={'F0','DecodeMgc','DecodeBap','WorldSynthesis','Resample','PhraseSynthNew','PhraseSynthDelete','PhraseSynthAddRequest','PhraseSynthSetCurves','PhraseSynthSynth','AvsMobFreeDouble','AvsMobFreeFloat','AvsMobBapSize'}

def project_ios(text, core):
    root=ET.fromstring(mobile.project(text,core))
    for f in root.findall('./PropertyGroup/TargetFramework'):f.text='net10.0-ios'
    for f in root.findall('./PropertyGroup/SupportedOSPlatformVersion'):f.text='16.0'
    ET.indent(root);return ET.tostring(root,encoding='unicode')+'\n'

def capture(*args):return subprocess.check_output([str(x) for x in args],text=True,timeout=90)
def run(*args):subprocess.run([str(x) for x in args],check=True,timeout=120)
def framework(lib, dest):
    # lipo + platform load command + exact legacy exports. Never accept simulator or macOS slices.
    run('xcrun','lipo','-verify_arch','arm64',lib)
    if capture('xcrun','lipo','-archs',lib).split()!=['arm64']:raise ValueError('thin arm64 required')
    info=capture('xcrun','vtool','-show-build',lib)
    if not re.search(r'(?m)^\s*platform\s+IOS\s*$',info) or not (minimum:=re.search(r'(?m)^\s*minos\s+(\d+(?:\.\d+)*)\s*$',info)) or tuple(map(int,minimum[1].split('.')))>(16,0,0):raise ValueError('iPhoneOS <=16.0 required')
    symbols={line.split()[-1].lstrip('_') for line in capture('xcrun','nm','-gU',lib).splitlines() if line.split()}
    # The exact mobile wrapper uses AvsMobFreeDouble/Float;  reject the newer ABI.
    if SYMBOLS-symbols or {'F0FrameCount','WorldSynthesisSampleCount'}&symbols:raise ValueError('Legacy ABI mismatch: '+str(sorted(SYMBOLS-symbols)))
    deps=[line.strip().split(' (compatibility version',1)[0] for line in capture('xcrun','otool','-L',lib).splitlines()[2:] if line.strip()]
    if any(not x.startswith(('/usr/lib/','/System/Library/Frameworks/')) for x in deps):raise ValueError('Unbundled dependency: '+str(deps))
    dest.mkdir(parents=True);binary=dest/'avs_mobwl';shutil.copy2(lib,binary);run('xcrun','install_name_tool','-id','@rpath/avs_mobwl.framework/avs_mobwl',binary)
    (dest/'Info.plist').write_bytes(plistlib.dumps(dict(CFBundleExecutable='avs_mobwl',CFBundleIdentifier='org.articlevideo.avs-mobwl',CFBundleInfoDictionaryVersion='6.0',CFBundleName='avs_mobwl',CFBundlePackageType='FMWK',CFBundleShortVersionString='1.0',CFBundleVersion='1',MinimumOSVersion='16.0',CFBundleSupportedPlatforms=['iPhoneOS'])))
    return hashlib.sha256(binary.read_bytes()).hexdigest()

def staged_files(tree):
    paths=list((tree/'avs-managed').rglob('*.dll'))+[tree/'avs-native/avs_mobwl.framework/avs_mobwl',tree/'avs-native/avs_mobwl.framework/Info.plist']
    return {p.relative_to(tree).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(paths)}

def verify(tree):
    record=json.loads((tree/'avs-ios-openutau384.json').read_text())
    if record.get('commit')!=mobile.COMMIT or record.get('files')!=staged_files(tree):raise ValueError('Prepared iOS dependency hash mismatch')
    for name in ('OpenUtau.Core.dll','OpenUtau.Plugin.Builtin.dll'):
        if not (tree/'avs-managed'/name).is_file():raise ValueError('Missing '+name)

def build_managed(tree,stage):
    output=stage/'managed-build';dest=tree/'avs-managed';deps=dest/'dependencies';deps.mkdir(parents=True)
    subprocess.run(['dotnet','build',str(tree/'OpenUtau.Plugin.Builtin/OpenUtau.Plugin.Builtin.csproj'),'-c','Release','-f','net10.0-ios','-r','ios-arm64','-o',str(output),'-p:CopyLocalLockFileAssemblies=true'],check=True,timeout=1800)
    required={'OpenUtau.Core.dll','OpenUtau.Plugin.Builtin.dll'}
    for name in required:shutil.copyfile(output/name,dest/name)
    # The adapter already supplies ONNX Runtime and GUI dependencies; do not replace those assemblies.
    provided=set() # Next has no preloaded managed assemblies; retain all managed dependencies.
    for path in output.glob('*.dll'):
        if path.name not in required|provided:shutil.copyfile(path,deps/path.name)

def prepare(dest,lib,source_only=False):
    dest=dest.resolve();lib=lib.resolve(strict=True);dest.parent.mkdir(parents=True,exist_ok=True)
    if dest.exists():raise ValueError('Use a new output directory')
    stage=pathlib.Path(tempfile.mkdtemp(prefix='avs-ios-core-',dir=dest.parent));repo=stage/'repo';tree=stage/'tree';tree.mkdir()
    try:
        mobile.git(['init',str(repo)]);mobile.git(['-C',str(repo),'-c','protocol.file.allow=never','fetch','--depth=1',mobile.URL,mobile.COMMIT])
        if mobile.git(['-C',str(repo),'rev-parse','FETCH_HEAD']).decode().strip()!=mobile.COMMIT:raise ValueError('Pinned source mismatch')
        with tarfile.open(fileobj=io.BytesIO(mobile.git(['-C',str(repo),'archive','--format=tar',mobile.COMMIT]))) as archive:
            for member in archive.getmembers():
                path=pathlib.PurePosixPath(member.name)
                if not(member.isfile() or member.isdir()) or path.is_absolute() or '..' in path.parts or '\\' in member.name:raise ValueError('Unsafe source archive')
            archive.extractall(tree,filter='data')
        core=tree/'OpenUtau.Core';builtin=tree/'OpenUtau.Plugin.Builtin'
        def convert(path,fn):path.write_text(fn(path.read_text(encoding='utf-8-sig')),encoding='utf-8')
        convert(core/'OpenUtau.Core.csproj',lambda s:project_ios(s,True));convert(builtin/'OpenUtau.Plugin.Builtin.csproj',lambda s:project_ios(s,False))
        convert(core/'Util/PathManager.cs',mobile.patch_path);convert(core/'Util/Onnx.cs',mobile.patch_android_onnx)
        wl=core/'Render/Worldline.cs'
        if hashlib.sha256(wl.read_bytes()).hexdigest()!='fccbf8f3a14d4d7f15840f294171b965d66fcf9e441793a2ac7eb5ef2f2227e7':raise ValueError('Pinned WORLDLINE source mismatch')
        convert(wl,lambda s:mobile.patch_pinned_worldline(s).replace('DllImport("avs_mobwl"','DllImport("@rpath/avs_mobwl.framework/avs_mobwl"'))
        # Verify that every legacy import uses the same packaged framework, not an Android SO.
        if re.search(r'DllImport\s*\(\s*"(?:worldline|avs_mobwl)"',wl.read_text()):raise ValueError('Unconverted WORLDLINE import')
        for name in ('AvsCoreRenderR128.cs','AvsMobileCoreHostE10d2g.cs','AvsMobileScore311.cs','AvsMobileJob311.cs','AvsMobileInterop311.cs'):shutil.copyfile(SUPPORT/'MobileCoreE10d2g'/name,core/name)
        digest=framework(lib,tree/'avs-native'/'avs_mobwl.framework')
        if not source_only:build_managed(tree,stage)
        (tree/'avs-ios-openutau384.json').write_text(json.dumps(dict(commit=mobile.COMMIT,framework_sha256=digest,files=staged_files(tree),status='SOURCE_PREPARED_NOT_COMPILED' if source_only else 'ASSEMBLIES_PREPARED_NOT_AOT_OR_DEVICE_TESTED'),indent=2))
        if not source_only:verify(tree)
        tree.rename(dest)
    finally:shutil.rmtree(stage,ignore_errors=True)
def auto_prepare(dest,cache,archive_cache=None,source_only=False,prepared_source=False):
    """Build the pinned legacy WORLDLINE source for iPhoneOS, then prepare managed Core."""
    import base64, os, platform
    if platform.system()!='Darwin':raise ValueError('Native iOS OpenUtau automatic preparation requires macOS and Xcode')
    dest=dest.resolve();cache=cache.resolve();cache.mkdir(parents=True,exist_ok=True)
    archive_cache=cache if archive_cache is None else pathlib.Path(archive_cache)
    if prepared_source:
        if not source_only or not dest.is_dir() or (dest/'avs-native').exists():raise ValueError('Expected fresh managed-only source')
        receipt=json.loads((dest/'avs-mobile-receipt.json').read_text())
        if receipt.get('commit')!=mobile.COMMIT or receipt.get('native_state')!='PENDING':raise ValueError('Expected pinned pending source')
    elif dest.exists():
        if source_only:raise ValueError("Use fresh source-only destination")
        verify(dest);return
    spec=importlib.util.spec_from_file_location('legacy',SUPPORT/'Build-MobileWorldline-Fix12.py');legacy=importlib.util.module_from_spec(spec);spec.loader.exec_module(legacy)
    common=legacy.common;git=shutil.which('git');cmake=shutil.which('cmake')
    if not git or not cmake:raise ValueError('Git and CMake required; prepare build tools first')
    sdk=capture('xcrun','--sdk','iphoneos','--show-sdk-path').strip()
    with tempfile.TemporaryDirectory(prefix='avs-ios-worldline445-',dir=cache) as td:
        scratch=pathlib.Path(td);checkout=scratch/'src';checkout.mkdir()
        common.run([git,'-C',checkout,'init','-q','--template=']);common.run([git,'-C',checkout,'-c','core.autocrlf=false','fetch','--depth=1','https://github.com/openutau/OpenUtau.git',legacy.COMMIT]);common.run([git,'-C',checkout,'-c','core.hooksPath='+str(scratch/'no-hooks'),'-c','core.autocrlf=false','checkout','--detach','FETCH_HEAD'])
        if capture(git,'-C',checkout,'rev-parse','HEAD').strip()!=legacy.COMMIT:raise ValueError('legacy commit mismatch')
        cpp=checkout/'cpp';deps=scratch/'deps';deps.mkdir();ws=(cpp/'WORKSPACE.bazel').read_text()
        for name,(url,prefix,integrity,patch) in common.DEPS.items():
            if not all(x in ws for x in (url,prefix,integrity)):raise ValueError('WORLDLINE dependency mismatch: '+name)
            archive=common.download(archive_cache,url,base64.b64decode(integrity).hex());common.extract(archive,prefix,deps/name)
            if patch:common.apply_pinned_patch(git,deps/name,subprocess.check_output([git,'-C',str(checkout),'show',f'{legacy.COMMIT}:cpp/third_party/{name}.patch']),common.PATCH_TARGETS[name])
        legacy.extract_absl(common.download(archive_cache,legacy.ABSL_URL,legacy.ABSL_SHA),deps);legacy.patch_source(cpp)
        build=scratch/'build';common.run([cmake,'-S',SUPPORT/'MobileWorldlineFix12','-B',build,'-DCMAKE_SYSTEM_NAME=iOS','-DCMAKE_OSX_SYSROOT='+sdk,'-DCMAKE_OSX_ARCHITECTURES=arm64','-DCMAKE_OSX_DEPLOYMENT_TARGET=16.0','-DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY','-DCMAKE_BUILD_TYPE=Release','-DOPENUTAU_CPP='+str(cpp),'-DWORLDLINE_DEPS='+str(deps)])
        common.run([cmake,'--build',build,'--config','Release','--target','avs_mobwl','--parallel',str(min(4,os.cpu_count() or 1))]);libs=list(build.rglob('libavs_mobwl.dylib'))
        if len(libs)!=1:raise ValueError('expected exactly one iPhoneOS WORLDLINE dylib')
        if prepared_source:framework(libs[0],dest/'avs-native/avs_mobwl.framework')
        else:prepare(dest,libs[0],source_only=source_only)
        if not source_only:verify(dest)
        notices=['OpenUtau '+legacy.COMMIT+'\n',(checkout/'LICENSE.txt').read_text(encoding='utf-8',errors='replace')]
        for d in sorted(deps.iterdir()):
            for f in sorted(d.iterdir()):
                if f.is_file() and f.name.lower().startswith(('license','copying','notice')):notices.append(d.name+'/'+f.name+'\n'+f.read_text(encoding='utf-8',errors='replace'))
        (dest/'NOTICE-WORLDLINE.txt').write_text('\n'.join(notices),encoding='utf-8')

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--dest',type=pathlib.Path);p.add_argument('--worldline',type=pathlib.Path);p.add_argument('--verify',type=pathlib.Path);p.add_argument('--auto',action='store_true');p.add_argument('--cache',type=pathlib.Path);a=p.parse_args()
    if a.auto and a.dest and a.cache and not (a.worldline or a.verify):auto_prepare(a.dest,a.cache)
    elif a.verify and not (a.dest or a.worldline or a.auto):verify(a.verify)
    elif a.dest and a.worldline and not a.verify:prepare(a.dest,a.worldline)
    else:p.error('Provide --verify, or both --dest and --worldline')
