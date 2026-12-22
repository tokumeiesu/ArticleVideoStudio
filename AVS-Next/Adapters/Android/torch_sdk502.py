"""Opt-in Android cross-build prerequisites; no hidden privilege escalation."""
import hashlib, os, re, shutil, stat, subprocess, tempfile, urllib.request, zipfile
from pathlib import Path, PurePosixPath

# Known Google Linux package; pinned against published downstream checksum.
SDK_URL='https://dl.google.com/android/repository/commandlinetools-linux-13114758_latest.zip'
SDK_SHA='7ec965280a073311c339e571cd5de778b9975026cfcbe79f2b1cdcb1e15317ee'
SETUP_ENV='AVS_NEXT_ANDROID_TORCH_SETUP502'
PACKAGES=('python3','python3-venv','git','curl','ca-certificates','openjdk-17-jdk-headless','build-essential','cmake','ninja-build','pkg-config','unzip')


def approved(env):return env.get(SETUP_ENV)=='1'


def wsl_packages(prefix, runner=subprocess.run):
    # Debian/Ubuntu package checks run as the ordinary WSL user. Only missing
    # packages trigger root commands, and caller must have GUI setup consent.
    probe=runner([*prefix,'dpkg-query','-W','-f=${Package} ${Status}\\n',*PACKAGES],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,encoding='utf-8',check=False)
    if probe.returncode not in (0,1):raise RuntimeError('WSL Debian/Ubuntu package manager unavailable')
    installed={line.split()[0] for line in probe.stdout.splitlines() if line.endswith(' install ok installed')}
    missing=[p for p in PACKAGES if p not in installed]
    if missing:
        root=[*prefix[:-1],'-u','root','--exec']
        runner([*root,'apt-get','update'],check=True)
        runner([*root,'env','DEBIAN_FRONTEND=noninteractive','apt-get','install','-y','--no-install-recommends',*missing],check=True)
        verify=runner([*prefix,'dpkg-query','-W','-f=${Package} ${Status}\\n',*PACKAGES],stdout=subprocess.PIPE,encoding='utf-8',check=True)
        if not set(PACKAGES)<={line.split()[0] for line in verify.stdout.splitlines() if line.endswith(' install ok installed')}:raise RuntimeError('WSL prerequisite installation incomplete')
    return missing


def download(path):
    with urllib.request.urlopen(SDK_URL,timeout=120) as src,path.open('xb') as dst:
        if src.geturl()!=SDK_URL:raise ValueError('unexpected Android tools URL')
        shutil.copyfileobj(src,dst,1024**2)


def digest(path):
    with path.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()


def unpack(archive,target,expected=SDK_SHA):
    if digest(archive)!=expected:raise ValueError('Android command-line tools SHA-256 mismatch')
    if target.exists() or target.is_symlink():raise ValueError('Android tools target already exists')
    target.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.sdk502-',dir=target.parent) as tmp:
        stage=Path(tmp)/'tools';stage.mkdir();seen=set()
        with zipfile.ZipFile(archive) as z:
            for entry in z.infolist():
                name=entry.filename.rstrip('/');p=PurePosixPath(name);mode=entry.external_attr>>16
                if (not name or '\\' in name or ':' in name or any(x in ('','.','..') for x in name.split('/')) or p.is_absolute() or p.parts[0]!='cmdline-tools' or stat.S_ISLNK(mode) or name.casefold() in seen):raise ValueError('unsafe Android tools archive path')
                seen.add(name.casefold())
                if len(p.parts)==1:
                    if not entry.is_dir():raise ValueError('invalid tools root')
                    continue
                dest=stage.joinpath(*p.parts[1:]);dest.parent.mkdir(parents=True,exist_ok=True)
                if entry.is_dir():dest.mkdir(exist_ok=True);continue
                with z.open(entry) as src,dest.open('xb') as dst:shutil.copyfileobj(src,dst,1024**2)
                dest.chmod(0o755 if p.parts[1]=='bin' or mode&0o111 else 0o644)
        if not (stage/'bin/sdkmanager').is_file() or not (stage/'source.properties').is_file() or not (stage/'lib').is_dir():raise ValueError('incomplete SDK command-line tools')
        stage.rename(target)


def ensure_sdk(root, *, transfer=download):
    # Linux tools must stay on a POSIX filesystem, separate from the Windows SDK.
    root=Path(root);target=root/'cmdline-tools'/'19.0'
    if target.is_symlink() or root.is_symlink():raise ValueError('linked Android SDK directory')
    if (target/'bin/sdkmanager').is_file():return root
    root.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.sdk-fetch502-',dir=root) as tmp:
        archive=Path(tmp)/'tools.zip';transfer(archive);unpack(archive,target)
    return root


def accept_licenses(sdk,env,runner=subprocess.run):
    manager=next(iter(sorted((sdk/'cmdline-tools').glob('*/bin/sdkmanager'))),None)
    if manager is None:raise RuntimeError('sdkmanager missing')
    runner([str(manager),'--sdk_root='+str(sdk),'--licenses'],env=env,input='y\n'*100,text=True,check=True,timeout=300)
