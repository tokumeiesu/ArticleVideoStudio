# SPDX-License-Identifier: GPL-3.0-only
"""Early OS/toolchain admission. Local observation only; never installs or signs."""
from dataclasses import dataclass,asdict
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import tempfile

GIB=1024**3
TARGETS={
    'windows':('Windows',('windows',),'avs_ffi.dll'),
    'linux':('Linux',('linux',),'libavs_ffi.so'),
    'android':('Android',('windows','linux','macos'),'libavs_ffi.so'),
    'macos':('macOS',('macos',),'libavs_ffi.a'),
    'ios':('iOS',('macos',),'libavs_ffi.a'),
}

@dataclass(frozen=True)
class Finding:
    severity: str
    code: str
    detail: str

class PreflightError(RuntimeError):pass

def route(target,host,cross_apple=False):
    if target not in TARGETS:raise ValueError('Unknown AVS target: '+str(target))
    if host not in ('windows','linux','macos'):return 'unsupported'
    if cross_apple:
        return 'apple-stage-only' if target in ('ios','macos') else 'unsupported'
    if host in TARGETS[target][1]:return 'native'
    if host=='windows' and target=='linux':return 'manager-wsl-linux'
    if host=='windows' and target in ('macos','ios'):return 'manager-wsl-apple'
    return 'unsupported'

def source_contracts(root):
    root=Path(root)
    release=json.loads((root/'NEXT-RELEASE.json').read_bytes())
    if set(release.get('targets',()))!=set(TARGETS) or release.get('coreAbi')!=1:
        raise PreflightError('AVS release target/ABI matrix is inconsistent')
    for name,(label,hosts,lib) in TARGETS.items():
        folder=root/'Adapters'/label; manifest=folder/'adapter.json'
        spec=json.loads(manifest.read_bytes())
        if (spec.get('schema')!=1 or spec.get('target')!=name or tuple(spec.get('hosts',()))!=hosts
                or spec.get('native')!=lib or spec.get('abi')!=release['coreAbi']):
            raise PreflightError(f'{label}: adapter target, host or native ABI disagrees with the release')
        for p in (folder/'build_adapter.py',folder/'native_library.dart'):
            if not p.is_file() or p.is_symlink() or not p.stat().st_size:
                raise PreflightError(f'{label}: incomplete adapter file {p.name}')

def can_symlink(work):
    try:
        with tempfile.TemporaryDirectory(prefix='.avs-link-probe-',dir=work) as tmp:
            base=Path(tmp);dest=base/'actual';dest.mkdir()
            link=base/'link';link.symlink_to(dest,target_is_directory=True)
            return link.is_symlink() and link.resolve()==dest.resolve()
    except OSError:return False

def capture(argv,cwd):
    return subprocess.run(argv,cwd=cwd,check=True,text=True,encoding='utf8',errors='replace',
                          stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=20).stdout.strip()

def inspect(target, work, *, host=None, environ=None, which=shutil.which, probe=capture,
            disk_usage=shutil.disk_usage, symlinks=can_symlink, bundled=False):
    host=host or {'Windows':'windows','Darwin':'macos','Linux':'linux'}.get(platform.system(),'unknown')
    env=os.environ if environ is None else environ
    work=Path(work)
    found=[]
    def add(severity,code,text):found.append(Finding(severity,code,text))
    def run(*args):
        try:return probe(args,work)
        except (OSError,subprocess.SubprocessError):return ''
    selected=route(target,host)
    if selected!='native':
        hint={'manager-wsl-linux':'Use Universal Manager with its Linux WSL route.',
              'manager-wsl-apple':'Use Universal Manager with its Apple WSL/xtool route; no signing proof.'}.get(
              selected,'Build on a supported OS for this target.')
        add('STOP','host-route',hint)
        return host,selected,found
    try:
        free=disk_usage(work).free
        if free<GIB//2:add('STOP','disk-space','Less than 512 MiB is available in the build folder. Free space and retry.')
        elif free<8*GIB:add('WARN','disk-space','Less than 8 GiB is available; an initial build may need more.')
    except OSError:add('WARN','disk-probe','Could not read available build storage.')
    if target=='windows':
        if not symlinks(work):add('STOP','windows-symlinks','Flutter plugins need directory links. Enable Windows Developer Mode and retry.')
        if not bundled and not (env.get('VSCMD_VER') or env.get('VSINSTALLDIR')):
            add('INFO','windows-vs','Run Flutter Doctor or Universal Manager to verify Visual Studio C++ / Windows SDK / CMake.')
    if target=='linux':
        # WebKit/GTK may be installed later via the existing approved adapter path.
        missing=[tool for tool in ('cmake','ninja','clang++','pkg-config') if not which(tool)]
        if missing:add('WARN','linux-tools','Missing from Linux PATH: '+', '.join(missing))
        if which('pkg-config') and not run('pkg-config','--modversion','gtk+-3.0'):
            add('WARN','linux-gtk','GTK 3 development files not found. Check the selected Linux/WSL environment.')
        if which('pkg-config') and not run('pkg-config','--modversion','webkit2gtk-4.1'):
            add('INFO','linux-webkit','WebKitGTK 4.1 will be checked by the Linux adapter.')
    if target=='android':
        java_home=env.get('JAVA_HOME')
        java=str(Path(java_home)/'bin'/('java.exe' if host=='windows' else 'java')) if java_home else which('java')
        java_banner=run(java,'-version') if java else ''
        version=re.search(r'version "(?:1\.)?(\d+)',java_banner)
        if not version or int(version[1])<17:
            add('WARN','android-java','Java 17+ not found on JAVA_HOME/PATH. A Flutter-configured JDK may still be used; check Flutter Doctor.')
        if not env.get('ANDROID_SDK_ROOT') or not (env.get('ANDROID_NDK_HOME') or env.get('ANDROID_NDK_ROOT')):
            add('STOP','android-sdk-ndk','Android SDK/NDK selection did not finish. Run Universal Manager one-click setup.')
    if target in ('macos','ios'):
        sdk='iphoneos' if target=='ios' else 'macosx'
        version=run('xcodebuild','-version')
        sdk_path=run('xcrun','--sdk',sdk,'--show-sdk-path')
        if not version.startswith('Xcode ') or not sdk_path or not Path(sdk_path).is_dir():
            add('STOP','apple-sdk',f'Full Xcode and the {sdk} SDK are required. Check the active Xcode in the developer settings.')
        if target=='ios':
            add('INFO','ios-signing','Toolchain readiness does not establish signing, provisioning, entitlements, or App Store eligibility.')
    return host,selected,found

def admit(target,work,report,*,bundled=False, prior_failure=None):
    host,selected,found=inspect(target,work,bundled=bundled)
    if prior_failure is not None:
        code,detail=prior_failure;found.append(Finding('STOP',code,str(detail)))
    blocked=[f for f in found if f.severity=='STOP']
    record={'schema':1,'target':target,'host':host,'route':selected,
            'status':'STOP' if blocked else 'CHECK_REQUIRED' if any(f.severity=='WARN' for f in found) else 'LOCAL_PREFLIGHT_OK',
            'runtimeVerified':False,'artifactGenerated':False,'signed':False,
            'findings':[asdict(f) for f in found]}
    report.write_text(json.dumps(record,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    for f in found:print(f'[PREFLIGHT {f.severity}] {f.code}: {f.detail}',flush=True)
    if blocked:raise PreflightError('; '.join(f.detail for f in blocked)+f' (診断: {report})')
    return record

