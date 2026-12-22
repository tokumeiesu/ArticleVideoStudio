"""Private build-tool environment and WSL dispatch for approved Android torch source.
No host-wide pip install, no automatic WSL installation or SDK licence acceptance.
"""
import argparse, json, os, platform, re, shutil, subprocess, sys, tempfile
from pathlib import Path
import torch_sdk502 as sdk502

CIBW_VERSION='4.3.5'
DISTRO_ENV='AVS_NEXT_ANDROID_TORCH_WSL_DISTRO501'
PROFILE_ENV='AVS_NEXT_ANDROID_TORCH_PROFILE506'

def build_profile(env):
    value=env.get(PROFILE_ENV,'cpu').strip().lower()
    if value not in ('cpu','vulkan'):raise ValueError('invalid Android torch build profile')
    return value


def wsl_prefix(env):
    distro=env.get(DISTRO_ENV,'').strip()
    if distro and (len(distro)>128 or any(ord(c)<32 for c in distro) or distro.startswith('-')):raise ValueError('invalid WSL distro')
    return ['wsl.exe',*(['-d',distro] if distro else []),'--exec']


def sdk_env(parent):
    env={k:v for k,v in parent.items() if k not in ('PYTHONHOME','PYTHONPATH','VIRTUAL_ENV','ANDROID_API_LEVEL')}
    candidates=[Path(x) for x in (env.get('ANDROID_HOME'),env.get('ANDROID_SDK_ROOT'),str(Path.home()/'Android/Sdk'),str(Path.home()/'Library/Android/sdk'),str(Path.home()/'.avs-next/AndroidTorchSDK502')) if x]
    sdk=next((p.resolve() for p in candidates if p.is_absolute() and p.is_dir() and any((p/'cmdline-tools').glob('*/bin/sdkmanager'))),None)
    if sdk is None:raise RuntimeError('Linux/macOS Android SDK with sdkmanager required (WSL needs a Linux SDK, not Windows SDK)')
    env.update(ANDROID_HOME=str(sdk),ANDROID_SDK_ROOT=str(sdk),ANDROID_API_LEVEL='26')
    for k in ('ANDROID_NDK_HOME','ANDROID_NDK_ROOT'):
        env.pop(k,None) # cibuildwheel selects its own target NDK
    java_home=env.get('JAVA_HOME','')
    if not shutil.which('java',path=env.get('PATH')) and not (java_home and (Path(java_home)/'bin/java').is_file()):raise RuntimeError('Java is required by Android SDK tools')
    if not shutil.which('curl',path=env.get('PATH')):raise RuntimeError('curl is required by Android SDK tools')
    return env


def provision(work,env,runner=subprocess.run):
    if sys.version_info<(3,11):raise RuntimeError('build host Python 3.11+ required')
    venv=work/'builder-venv';python=venv/'bin/python'
    runner([sys.executable,'-m','venv',str(venv)],env=env,check=True)
    runner([str(python),'-m','pip','--isolated','install','--index-url','https://pypi.org/simple','--only-binary=:all:','cibuildwheel=='+CIBW_VERSION],env=env,check=True)
    runner([str(python),'-m','pip','--isolated','check'],env=env,check=True)
    return python


def host_worker(commit,destination,*,setup=False,runner=subprocess.run,profile=None):
    if not re.fullmatch('[0-9a-f]{40}',commit):raise ValueError('invalid source commit')
    if not ((sys.platform=='linux' and platform.machine()=='x86_64') or (sys.platform=='darwin' and platform.machine() in ('arm64','x86_64'))):raise RuntimeError('unsupported POSIX Android build host')
    parent=dict(os.environ)
    parent[PROFILE_ENV]=build_profile(parent if profile is None else {PROFILE_ENV:profile})
    if setup and sys.platform=='linux':
        try:env=sdk_env(parent)
        except RuntimeError:
            sdk=sdk502.ensure_sdk(Path.home()/'.avs-next/AndroidTorchSDK502')
            parent.update(ANDROID_HOME=str(sdk),ANDROID_SDK_ROOT=str(sdk))
            env=sdk_env(parent)
        sdk502.accept_licenses(Path(env['ANDROID_HOME']),env,runner=runner)
    else:env=sdk_env(parent)
    # WSL compilation takes place on its native filesystem, never /mnt/c.
    with tempfile.TemporaryDirectory(prefix='avs-torch501-',dir=Path.home()) as tmp:
        work=Path(tmp);python=provision(work,env,runner)
        runner([str(python),'-B',str(Path(__file__).resolve()),'--inner',commit,str(work),str(destination)],env=env,check=True)


def inner(commit,work,destination):
    import torch_source500 as source
    import importlib.metadata
    if importlib.metadata.version('cibuildwheel')!=CIBW_VERSION:raise ValueError('unexpected builder version')
    wheel,report=source.run_build(commit,work)
    report.update(host=sys.platform+'-'+platform.machine(),toolchain_policy=501,profile=build_profile(os.environ))
    shutil.copyfile(wheel,destination/wheel.name)
    (destination/'builder.json').write_text(json.dumps(report,sort_keys=True),encoding='utf8')


def build(commit,work,*,runner=subprocess.run):
    if not re.fullmatch('[0-9a-f]{40}',commit):raise ValueError('invalid source commit')
    profile=build_profile(os.environ)
    destination=work/'result';destination.mkdir()
    if sys.platform=='win32':
        prefix=wsl_prefix(os.environ)
        setup=sdk502.approved(os.environ)
        if setup:sdk502.wsl_packages(prefix,runner=runner)
        def mapped(p):
            value=runner([*prefix,'wslpath','-a',str(p.resolve())],check=True,encoding='utf-8',stdout=subprocess.PIPE).stdout.strip()
            if not value.startswith('/') or '\n' in value:raise ValueError('invalid WSL path')
            return value
        script=mapped(Path(__file__));out=mapped(destination)
        runner([*prefix,'python3','-B',script,'--host',commit,out,*(['--setup'] if setup else []),*(['--profile',profile] if profile!='cpu' else [])],check=True)
    else:host_worker(commit,destination,setup=sdk502.approved(os.environ),runner=runner,profile=profile)
    wheels=list(destination.glob('*.whl'))
    receipt=destination/'builder.json'
    if len(wheels)!=1 or wheels[0].is_symlink() or receipt.is_symlink() or not receipt.is_file():raise ValueError('invalid build result')
    report=json.loads(receipt.read_text(encoding='utf8'))
    if report.get('commit')!=commit or report.get('cibuildwheel')!=CIBW_VERSION or report.get('device_tested') is not False or report.get('toolchain_policy')!=501 or report.get('profile','cpu')!=profile:raise ValueError('source build receipt mismatch')
    return wheels[0],report


if __name__=='__main__':
    p=argparse.ArgumentParser();g=p.add_mutually_exclusive_group(required=True);g.add_argument('--host',nargs=2);g.add_argument('--inner',nargs=3);p.add_argument('--setup',action='store_true');p.add_argument('--profile',choices=['cpu','vulkan'],default='cpu');a=p.parse_args()
    if a.host:host_worker(a.host[0],Path(a.host[1]),setup=a.setup,profile=a.profile)
    else:inner(a.inner[0],Path(a.inner[1]),Path(a.inner[2]))
