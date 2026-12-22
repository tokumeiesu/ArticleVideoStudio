"""Opt-in experimental upstream Python wheel cross-build; never substitute LibTorch.
Only a user-approved exact upstream commit is built. No device-side build/code install.
"""
import importlib.metadata, json, os, platform, re, shutil, subprocess, sys, tempfile
from pathlib import Path
import torch_bundle498 as bundle
import torch_toolchain501 as tools

COMMIT_ENV='AVS_NEXT_ANDROID_TORCH_SOURCE500'
UPSTREAM='https://github.com/pytorch/pytorch.git'


def approved_commit():
    value=os.environ.get(COMMIT_ENV,'').strip()
    if value and not re.fullmatch('[0-9a-f]{40}',value):
        raise ValueError(COMMIT_ENV+' must be an explicitly approved full lowercase upstream commit SHA')
    return value


def host_supported():
    return (sys.platform=='linux' and platform.machine()=='x86_64') or (sys.platform=='darwin' and platform.machine() in ('arm64','x86_64'))


def build_env(parent):
    # Avoid inheriting unrelated CIBW options or desktop compiler settings.
    env={k:v for k,v in parent.items() if not k.startswith(('CIBW_','SKBUILD_','CMAKE_')) and k not in ('CC','CXX','CFLAGS','CXXFLAGS','LDFLAGS','PYTHONPATH','PYTHONHOME','_PYTHON_HOST_PLATFORM','_PYTHON_SYSCONFIGDATA_NAME','ARCHFLAGS')}
    env.update(CIBW_BUILD='cp314-android_arm64_v8a',CIBW_ARCHS_ANDROID='arm64_v8a',CIBW_TEST_SKIP='*',CIBW_BUILD_VERBOSITY='1',CIBW_ENVIRONMENT_ANDROID='BUILD_PYTHON=ON BUILD_TEST=OFF USE_CUDA=OFF USE_ROCM=OFF USE_XPU=OFF USE_DISTRIBUTED=OFF USE_VULKAN=OFF',GIT_TERMINAL_PROMPT='0',GIT_CONFIG_NOSYSTEM='1',GIT_CONFIG_GLOBAL=os.devnull)
    if tools.build_profile(parent)=='vulkan':
        env['CIBW_ENVIRONMENT_ANDROID']=env['CIBW_ENVIRONMENT_ANDROID'].replace('USE_VULKAN=OFF','USE_VULKAN=ON')
    return env


def run_build(commit,work,*,runner=subprocess.run):
    if not re.fullmatch('[0-9a-f]{40}',commit):raise ValueError('invalid source commit')
    if not host_supported():raise RuntimeError('Android source cross-build needs Linux x86_64 or macOS; Windows native build is unsupported (use a Linux build host)')
    git=shutil.which('git')
    if not git:raise RuntimeError('git is missing')
    try:version=importlib.metadata.version('cibuildwheel')
    except importlib.metadata.PackageNotFoundError as e:raise RuntimeError('cibuildwheel is not installed in the build Python; Android-enabled cibuildwheel required') from e
    src=work/'source';out=work/'wheelhouse';src.mkdir();out.mkdir();env=build_env(os.environ)
    def run(args,*,capture=False):
        return runner(args,cwd=src,env=env,check=True,text=True,stdout=subprocess.PIPE if capture else None)
    run([git,'init','--quiet'])
    run([git,'remote','add','origin',UPSTREAM])
    run([git,'fetch','--depth=1','origin',commit])
    run([git,'checkout','--detach','FETCH_HEAD'])
    if run([git,'rev-parse','HEAD'],capture=True).stdout.strip()!=commit:raise ValueError('upstream checkout identity mismatch')
    run([git,'-c','protocol.file.allow=never','submodule','update','--init','--recursive','--depth=1'])
    submodules=run([git,'submodule','status','--recursive'],capture=True).stdout.splitlines()
    if any(not line.startswith(' ') for line in submodules):raise ValueError('submodule identity mismatch')
    run([sys.executable,'-m','cibuildwheel','--platform','android','--output-dir',str(out),str(src)])
    wheels=list(out.glob('*.whl'))
    if len(wheels)!=1:raise ValueError('source build must produce exactly one wheel')
    return wheels[0],dict(commit=commit,upstream=UPSTREAM,cibuildwheel=version,submodules=submodules,device_tested=False)


def prepare(ctx,archive,commit,*,acquirer,cache,builder=None):
    if not re.fullmatch('[0-9a-f]{40}',commit):raise ValueError('invalid source commit')
    assets=ctx.source/'Flutter/assets/embedded_python'
    cache.mkdir(parents=True,exist_ok=True)
    policy=dict(schema=501,commit=commit,target=bundle.TARGET,cibuildwheel=tools.CIBW_VERSION,profile=tools.build_profile(os.environ))
    receipts=cache/'source501';receipts.mkdir(exist_ok=True)
    if receipts.is_symlink():raise ValueError('linked source receipts')
    record=receipts/(bundle.stable(policy)+'.json')
    if record.exists() or record.is_symlink():
        if record.is_symlink() or not record.is_file() or record.stat().st_size>1024**2:raise ValueError('invalid source receipt')
        data=json.loads(record.read_text(encoding='utf8'))
        if data.get('policy')!=policy or not re.fullmatch('[0-9a-f]{64}',data.get('wheelhouse','')):raise ValueError('source cache policy mismatch')
        folder=cache/data['wheelhouse'];lock=folder/'lock498.json'
        if folder.is_symlink() or lock.is_symlink() or not lock.is_file() or bundle.digest(lock)!=data.get('lock_sha256'):raise ValueError('source cache lock mismatch')
        provenance=data['provenance']
        if provenance.get('commit')!=commit or provenance.get('device_tested') is not False or provenance.get('profile','cpu')!=policy['profile']:raise ValueError('source cache provenance mismatch')
        report=bundle.stage(lock.resolve(),archive,assets)
        report['source_build']={**provenance,'cache_reused':True}
        return report
    with tempfile.TemporaryDirectory(prefix='.source501-',dir=cache) as temp:
        work=Path(temp)
        wheel,provenance=(builder or tools.build)(commit,work)
        if provenance.get('commit')!=commit or provenance.get('device_tested') is not False or provenance.get('profile','cpu')!=policy['profile']:raise ValueError('source build provenance mismatch')
        lock=acquirer(cache,assets,local_torch=wheel).absolute()
        if lock.parent.parent!=cache.absolute() or not re.fullmatch('[0-9a-f]{64}',lock.parent.name) or lock.name!='lock498.json' or lock.parent.is_symlink() or lock.is_symlink():raise ValueError('invalid source wheelhouse path')
        # Validate and stage on the same filesystem as the original archive. A cache
        # publication error must not leave an unreported partially installed bundle.
        with tempfile.TemporaryDirectory(prefix='.torch501-',dir=archive.parent) as tmp:
            candidate=Path(tmp)/archive.name;shutil.copyfile(archive,candidate)
            report=bundle.stage(lock.resolve(),candidate,assets)
            data=dict(policy=policy,wheelhouse=lock.parent.name,lock_sha256=bundle.digest(lock),provenance=provenance)
            receipt=work/'receipt.json';receipt.write_text(json.dumps(data,sort_keys=True),encoding='utf8')
            # A concurrent successful build can publish a different valid closure.
            # Do not overwrite its receipt; the current validated candidate is still usable.
            try:os.link(receipt,record)
            except FileExistsError:pass
            candidate.replace(archive)
        report['source_build']={**provenance,'cache_reused':False}
        return report
