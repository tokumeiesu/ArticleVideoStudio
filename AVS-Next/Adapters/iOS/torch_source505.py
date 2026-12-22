"""Experimental, approved iPhoneOS Python torch wheel build on native macOS.
Windows/WSL/xtool consumers may supply a separately built, hash-pinned wheel.
Never relabel a desktop wheel or use LibTorch in place of Python torch.
"""
import os, platform, re, shutil, subprocess, sys, zipfile
from pathlib import Path
from email.parser import BytesParser

COMMIT_ENV='AVS_NEXT_IOS_TORCH_SOURCE505'
WHEEL_ENV='AVS_NEXT_IOS_TORCH_WHEEL505'
HASH_ENV='AVS_NEXT_IOS_TORCH_SHA256505'
UPSTREAM='https://github.com/pytorch/pytorch.git'
CIBW_VERSION='4.3.5'


def approved(env=os.environ):
    commit=env.get(COMMIT_ENV,'').strip();raw=env.get(WHEEL_ENV,'').strip();digest=env.get(HASH_ENV,'').strip()
    if commit and not re.fullmatch('[0-9a-f]{40}',commit):raise ValueError('iOS torch requires an approved full commit SHA')
    if bool(raw)!=bool(digest) or (digest and not re.fullmatch('[0-9a-f]{64}',digest)):raise ValueError('iOS local wheel requires path and SHA-256')
    if raw and commit:raise ValueError('choose either iOS source commit or local wheel')
    if raw and (not Path(raw).is_absolute() or Path(raw).is_symlink() or not Path(raw).is_file()):raise ValueError('invalid iOS local wheel path')
    return commit,Path(raw) if raw else None,digest


def inspect_wheel(path,assets,expected_hash=None):
    import torch_acquire503 as a
    import ios_native496 as native
    if path.is_symlink() or not path.is_file() or not 0<path.stat().st_size<=native.MAX_WHEEL:raise ValueError('invalid local iOS torch wheel')
    digest=native.legacy.digest(path)
    if expected_hash and digest!=expected_hash:raise ValueError('local iOS torch wheel hash mismatch')
    with a.helpers(assets) as c:
        name,v,_,tags=c.parse_wheel_filename(path.name);t=a.target()
        if name!='torch' or not any(c.compatible494(tag,t) for tag in tags):raise ValueError('local wheel is not iPhoneOS Python torch')
        with zipfile.ZipFile(path) as z:
            metas=[i for i in z.infolist() if re.fullmatch(r'[^/]+\.dist-info/METADATA',i.filename)]
            if len(metas)!=1 or metas[0].file_size>512*1024:raise ValueError('local torch wheel metadata missing')
            m=BytesParser().parsebytes(z.read(metas[0]))
        if c.canonicalize_name(m.get('Name',''))!='torch' or m.get('Version')!=str(v):raise ValueError('local torch wheel metadata identity mismatch')
        meta=c.meta493(dict(requires_dist=m.get_all('Requires-Dist',[]),provides_extra=m.get_all('Provides-Extra',[]),requires_python=m.get('Requires-Python','')))
        if not c.SpecifierSet(meta['requires_python']).contains(t['python_full_version'],prereleases=True):raise ValueError('local torch wheel Python version mismatch')
        return dict(name='torch',version=str(v),filename=path.name,size=path.stat().st_size,sha256=digest,url='avs-local:'+digest+'/'+path.name),meta


def build_env(parent):
    env={k:v for k,v in parent.items() if not k.startswith(('CIBW_','SKBUILD_','CMAKE_')) and k not in ('CC','CXX','CFLAGS','CXXFLAGS','LDFLAGS','PYTHONPATH','PYTHONHOME','SDKROOT','ARCHFLAGS','_PYTHON_HOST_PLATFORM','_PYTHON_SYSCONFIGDATA_NAME','MACOSX_DEPLOYMENT_TARGET')}
    env.update(CIBW_BUILD='cp315-ios_arm64_iphoneos',CIBW_ARCHS_IOS='arm64_iphoneos',CIBW_TEST_SKIP='*',IPHONEOS_DEPLOYMENT_TARGET='16.0',CIBW_ENVIRONMENT_IOS='BUILD_PYTHON=ON BUILD_TEST=OFF USE_CUDA=OFF USE_ROCM=OFF USE_XPU=OFF USE_DISTRIBUTED=OFF USE_MPS=OFF',GIT_TERMINAL_PROMPT='0',GIT_CONFIG_NOSYSTEM='1',GIT_CONFIG_GLOBAL=os.devnull)
    return env


def build(commit,work,*,runner=subprocess.run):
    if not re.fullmatch('[0-9a-f]{40}',commit):raise ValueError('invalid iOS source commit')
    if sys.platform!='darwin' or platform.machine() not in ('arm64','x86_64'):raise RuntimeError('iOS Python wheel source build requires native macOS/Xcode; supply a hash-pinned device wheel on Windows/WSL')
    git=shutil.which('git');xcrun=shutil.which('xcrun')
    if not git or not xcrun:raise RuntimeError('Git and Xcode SDK required')
    env=build_env(os.environ)
    runner([xcrun,'--sdk','iphoneos','--show-sdk-path'],env=env,check=True)
    src=work/'source';out=work/'wheelhouse';src.mkdir();out.mkdir()
    venv=work/'builder-venv';python=venv/'bin/python'
    runner([sys.executable,'-m','venv',str(venv)],env=env,check=True)
    runner([str(python),'-m','pip','--isolated','install','--index-url','https://pypi.org/simple','--only-binary=:all:','cibuildwheel=='+CIBW_VERSION],env=env,check=True)
    runner([str(python),'-m','pip','--isolated','check'],env=env,check=True)
    def run(args,capture=False):return runner(args,cwd=src,env=env,check=True,text=True,stdout=subprocess.PIPE if capture else None)
    run([git,'init','--quiet']);run([git,'remote','add','origin',UPSTREAM]);run([git,'fetch','--depth=1','origin',commit]);run([git,'checkout','--detach','FETCH_HEAD'])
    if run([git,'rev-parse','HEAD'],True).stdout.strip()!=commit:raise ValueError('iOS upstream checkout mismatch')
    run([git,'-c','protocol.file.allow=never','submodule','update','--init','--recursive','--depth=1'])
    submodules=run([git,'submodule','status','--recursive'],True).stdout.splitlines()
    if any(not x.startswith(' ') for x in submodules):raise ValueError('iOS submodule mismatch')
    run([str(python),'-m','cibuildwheel','--platform','ios','--output-dir',str(out),str(src)])
    wheels=list(out.glob('*.whl'))
    if len(wheels)!=1 or wheels[0].is_symlink():raise ValueError('iOS source build must produce exactly one wheel')
    return wheels[0],dict(commit=commit,upstream=UPSTREAM,cibuildwheel=CIBW_VERSION,submodules=submodules,device_tested=False)
