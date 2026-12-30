"""Foundation Apple Metal/CPU diffusion framework, built before device signing."""
from build_speed import cmake_jobs
import hashlib, json, os, plistlib, shutil, subprocess, zipfile
from pathlib import Path
import ios_ditto as ditto
import ios_python_bundle as legacy
COMMIT='e92e86fb11b3028ac9edaf63d93709801d106b12'
REPO='https://github.com/leejet/stable-diffusion.cpp.git'
NAME='AvsDiffusion'
REL=Path('Frameworks')/(NAME+'.framework')
SYMBOLS=('avs_diffusion_e11_abi','avs_diffusion_graph_abi','avs_diffusion_e11_backend','avs_diffusion_job290','avs_diffusion_job290_abi','avs_diffusion_video444_290')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def receipt(binary,licenses):return {'commit':COMMIT,'backends':['cpu','metal'],'abi':11003,'graphAbi':1,'jobAbi':290,'sha256':sha(binary),'licensesSha256':sha(licenses)}
def verify(bundle):
    fw=bundle/REL;binary=fw/NAME;licenses=fw/'LICENSES.zip';info=fw/'Info.plist';record=fw/'source.json'
    if any(p.is_symlink() for p in (fw,fw.parent,binary,licenses,info,record)):raise ValueError('Linked diffusion framework')
    if not all(p.is_file() for p in (binary,licenses,info,record)):raise ValueError('Missing diffusion framework files')
    h=ditto.native_header(binary.read_bytes())
    if h['filetype']!=6 or h['minimum_os']!=0x100000:raise ValueError('Diffusion requires iOS 16 ARM64 device dylib')
    if any(not d.startswith(('/usr/lib/','/System/Library/Frameworks/')) for d in h['dependencies']):raise ValueError('Unexpected diffusion native dependency')
    if not any('/Metal.framework/' in d for d in h['dependencies']):raise ValueError('Metal framework dependency missing')
    i=plistlib.loads(info.read_bytes())
    if i.get('CFBundleExecutable')!=NAME or i.get('CFBundleSupportedPlatforms')!=['iPhoneOS'] or i.get('CFBundlePackageType')!='FMWK' or i.get('MinimumOSVersion')!='16.0':raise ValueError('Diffusion framework metadata mismatch')
    if json.loads(record.read_text())!=receipt(binary,licenses):raise ValueError('Diffusion source provenance mismatch')
    with zipfile.ZipFile(licenses) as z:
        if 'LICENSE' not in z.namelist() or not z.read('LICENSE') or z.testzip():raise ValueError('Diffusion license missing')
    return fw

def prepare(ctx):
    work=ctx.work/'Diffusion290';work.mkdir();src=work/'source';src.mkdir();git=ctx.executable('git');cmake=ctx.executable('cmake')
    ctx.run(git,'init',cwd=src);ctx.run(git,'-c','core.hooksPath='+os.devnull,'fetch','--depth=1','--no-tags',REPO,COMMIT,cwd=src);ctx.run(git,'-c','core.hooksPath='+os.devnull,'checkout','--detach','FETCH_HEAD',cwd=src)
    if subprocess.check_output([git,'rev-parse','HEAD'],cwd=src,text=True).strip()!=COMMIT or not (src/'include/stable-diffusion.h').is_file() or not (src/'LICENSE').is_file():raise ValueError('Diffusion fixed source identity mismatch')
    ctx.run(git,'-c','core.hooksPath='+os.devnull,'submodule','update','--init','--recursive','--depth=1',cwd=src)
    if any(not line.startswith(' ') for line in subprocess.check_output([git,'submodule','status','--recursive'],cwd=src,text=True).splitlines()):raise ValueError('Diffusion submodule mismatch')
    if subprocess.check_output([git,'status','--porcelain','--untracked-files=all','--ignore-submodules=none'],cwd=src,text=True).strip():raise ValueError('Dirty fixed source')
    shutil.copy2(ctx.source/'Adapters/iOS/Diffusion290.cmake.txt',work/'CMakeLists.txt');shutil.copy2(ctx.source/'Core/native_diffusion/AvsDiffusionJob290.cpp',work/'AvsDiffusionJob290.cpp')
    bridge=ctx.source/'Flutter/assets/environment/diffusion';sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
    if not sdk or not Path(sdk).is_dir():raise ValueError('iPhoneOS SDK unavailable')
    out=work/'out';ctx.run(cmake,'-S',work,'-B',out,'-G','Unix Makefiles','-DCMAKE_SYSTEM_NAME=iOS','-DCMAKE_OSX_SYSROOT='+sdk,'-DCMAKE_OSX_ARCHITECTURES=arm64','-DCMAKE_OSX_DEPLOYMENT_TARGET=16.0','-DCMAKE_BUILD_TYPE=Release','-DAVS_APPLE_METAL386=ON','-DAVS_SD_SOURCE='+src.as_posix(),'-DAVS_BRIDGE='+bridge.as_posix(),cwd=work)
    ctx.run(cmake,'--build',out,'--target',NAME,'--parallel',str(cmake_jobs(4)),cwd=work)
    stage=work/'bundle';info={'CFBundleIdentifier':'org.articlevideo.diffusion','CFBundleName':NAME,'CFBundleExecutable':NAME,'CFBundlePackageType':'FMWK','CFBundleVersion':'290','CFBundleShortVersionString':'1.0','CFBundleSupportedPlatforms':['iPhoneOS'],'MinimumOSVersion':'16.0'}
    binary=legacy.framework(stage,NAME,out/NAME,info);licenses=binary.parent/'LICENSES.zip'
    with zipfile.ZipFile(licenses,'w',zipfile.ZIP_DEFLATED) as z:
        for p in sorted(src.rglob('*')):
            rel=p.relative_to(src)
            if p.is_file() and not p.is_symlink() and '.git' not in rel.parts and p.name.upper().split('.')[0] in ('LICENSE','COPYING','NOTICE'):z.write(p,rel.as_posix())
    (binary.parent/'source.json').write_text(json.dumps(receipt(binary,licenses),sort_keys=True),encoding='utf8');verify(stage)
    symbols=subprocess.check_output(['xcrun','nm','-gU',str(binary)],text=True)
    if not all(any(line.split()[-1:]==['_'+sym] for line in symbols.splitlines()) for sym in SYMBOLS):raise ValueError('Diffusion ABI exports missing')
    ids=subprocess.check_output(['xcrun','otool','-D',str(binary)],text=True).splitlines()
    if '@rpath/AvsDiffusion.framework/AvsDiffusion' not in [line.strip() for line in ids]:raise ValueError('Diffusion framework install name mismatch')

def attach(ctx,bundle):
    source=verify(ctx.work/'Diffusion290/bundle');dst=bundle/REL;dst.parent.mkdir(exist_ok=True)
    if dst.exists() or dst.is_symlink():raise ValueError('Diffusion framework collision')
    shutil.copytree(source,dst)
    for p in source.iterdir():
        if sha(p)!=sha(dst/p.name):raise ValueError('Diffusion framework copy mismatch')
    verify(bundle);print('[PASS] iOS diffusion CPU/Metal framework attached before signing',flush=True)
