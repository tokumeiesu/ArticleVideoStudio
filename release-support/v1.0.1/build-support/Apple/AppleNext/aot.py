"""Linux-hosted Apple gen_snapshot for the exact Dart revision bundled with AVS Next."""
import argparse
import ast
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from engine import REV, TC, sha, verify_macho
from apple_assets import verify_sdk_output, MANIFEST_FILE, linked

LEGACY_WORK = Path.home() / '.cache/avs-next-apple'
CACHE_ROOT = LEGACY_WORK / 'aot-checkouts-v2'
WORK = CACHE_ROOT / 'checkout-0'
DEPOT = WORK / 'depot_tools'
SDK = WORK / 'dart/sdk'
DART = 'a1c36d80a694895d4174b7229251261d7d524d2d'
DEPOT_REV = '7dfda775af57078bb780b7852fcec1bf31659a34'
BUILD_SHA = 'b925a78280604c7975c01a0d5eaa230e282c6500e41ee1100db7607a1287c548'
CONFIG = """solutions = [{"name": "sdk", "url": "https://dart.googlesource.com/sdk.git", "deps_file": "DEPS", "managed": True, "custom_vars": {"download_emscripten":False, "checkout_llvm":False}}]
"""


def run(*args, cwd=None):
    print('>', *args, flush=True)
    subprocess.run(args, cwd=SDK if cwd is None else cwd, check=True)


@contextmanager
def dart_cache_lock():
    # All Apple AOT users of this WSL home share both the Dart source and
    # GN Product output. In particular iOS arm64 and macOS arm64 must not
    # reconfigure that directory concurrently.
    import fcntl
    if linked(LEGACY_WORK) or linked(CACHE_ROOT):
        raise ValueError('Linked Apple cache directory')
    CACHE_ROOT.mkdir(parents=True,exist_ok=True)
    path=CACHE_ROOT/'dart-compiler.lock'
    if linked(path):
        raise ValueError('Linked Apple cache lock')
    with path.open('a+b') as f:
        fcntl.flock(f,fcntl.LOCK_EX)
        try:yield
        finally:fcntl.flock(f,fcntl.LOCK_UN)

def checkout_identity():
    return {'schema':2,'dart':DART,'depotTools':DEPOT_REV,
            'configurationSha256':hashlib.sha256(CONFIG.encode()).hexdigest(),
            'buildRulesSha256':BUILD_SHA}

def git_output(repo,*args):
    return subprocess.check_output(['git',*args],cwd=repo,text=True).strip()


def clean_git_revision(repo):
    if linked(repo) or linked(repo/'.git') or not (repo/'.git').exists():
        raise ValueError('Unsafe or missing Git checkout: '+str(repo))
    if git_output(repo,'status','--porcelain','--untracked-files=no','--ignore-submodules=none'):
        raise ValueError('Tracked Dart checkout files changed: '+str(repo))
    return git_output(repo,'rev-parse','HEAD')


def checkout_snapshot(work,sdk,depot):
    if any(linked(p) for p in (work,sdk.parent,sdk,depot)):
        raise ValueError('Linked Dart checkout')
    config=sdk.parent/'.gclient'
    entry_file=sdk.parent/'.gclient_entries'
    if any(linked(p) for p in (config,entry_file)) or config.read_text().strip()!=CONFIG.strip():
        raise ValueError('Unrecognized gclient configuration')
    if entry_file.stat().st_size>1024*1024:
        raise ValueError('Oversized gclient checkout inventory')
    tree=ast.parse(entry_file.read_text())
    if (len(tree.body)!=1 or not isinstance(tree.body[0],ast.Assign)
            or len(tree.body[0].targets)!=1 or not isinstance(tree.body[0].targets[0],ast.Name)
            or tree.body[0].targets[0].id!='entries'):
        raise ValueError('Unrecognized gclient checkout inventory')
    entries=ast.literal_eval(tree.body[0].value)
    if not isinstance(entries,dict) or 'sdk' not in entries or len(entries)>512:
        raise ValueError('Malformed Dart checkout inventory')
    tools={n:sdk/n for n in ('buildtools/ninja/ninja','tools/gn.py')}
    optional='buildtools/linux64/gn'
    alias=sdk/optional
    if alias.is_symlink():
        # Dart's gclient hook links linux64/gn to the local CIPD GN binary.
        canonical=sdk/'buildtools/gn'
        if alias.parent.is_symlink() or canonical.parent.is_symlink() or alias.resolve(strict=True)!=canonical or linked(canonical):
            raise ValueError('Unexpected Dart GN symlink')
        tools[optional]=canonical
    elif alias.exists():tools[optional]=alias
    if any(linked(p) or not p.is_file() for p in tools.values()):
        raise ValueError('Incomplete Dart or Ninja tools')
    if clean_git_revision(sdk)!=DART or clean_git_revision(depot)!=DEPOT_REV:
        raise ValueError('Wrong Dart or depot_tools revision')
    revisions={}
    for name,url in sorted(entries.items()):
        path=Path(name)
        if not path.parts or path.parts[0]!='sdk' or '..' in path.parts or path.is_absolute():
            raise ValueError('Invalid gclient dependency path')
        repo=sdk.parent/path
        if any(linked(p) for p in (repo,*repo.parents) if p.is_relative_to(sdk)):
            raise ValueError('Linked Dart dependency')
        if name!='sdk' and url is not None and (repo/'.git').exists():
            revisions[name]=clean_git_revision(repo)
    return {**checkout_identity(),'entriesSha256':hashlib.sha256(entry_file.read_bytes()).hexdigest(),
            'gitDependencies':revisions,'toolHashes':{n:sha(p) for n,p in tools.items()}}


def checkout_ready(work=WORK,sdk=SDK,depot=DEPOT):
    try:
        receipt=work/'dart-checkout.json'
        return not linked(receipt) and json.loads(receipt.read_text())==checkout_snapshot(work,sdk,depot)
    except (OSError,TypeError,SyntaxError,ValueError,subprocess.SubprocessError):
        return False


def select_checkout(allow_new):
    global WORK,SDK,DEPOT
    # Never synchronize into an existing unverified source directory, including
    # v4.07's legacy Dart checkout with the in-place GN compatibility change.
    free=None
    for index in range(32):
        work=CACHE_ROOT/f'checkout-{index}'
        sdk=work/'dart/sdk'
        depot=work/'depot_tools'
        if checkout_ready(work,sdk,depot):
            WORK,SDK,DEPOT=work,sdk,depot
            print('[CACHE] Verified isolated Dart SDK checkout',flush=True)
            return False
        if free is None and not linked(work) and not work.exists():
            free=work
    if free is not None and allow_new:
        free.mkdir()
        WORK,SDK,DEPOT=free,free/'dart/sdk',free/'depot_tools'
        return True
    raise ValueError('No verified isolated Dart checkout; approve Dart AOT source preparation')


def sync_cached():
    if not select_checkout(True):return
    old_path=os.environ['PATH']
    os.environ['PATH']=str(DEPOT)+':'+old_path
    try:
        sync()
        snapshot=checkout_snapshot(WORK,SDK,DEPOT)
        with tempfile.NamedTemporaryFile(mode='w',dir=WORK,prefix='.dart-checkout-',delete=False) as f:
            json.dump(snapshot,f);p=Path(f.name)
        try:
            os.replace(p,WORK/'dart-checkout.json')
        finally:
            p.unlink(missing_ok=True)
    finally:
        os.environ['PATH']=old_path

def safe_jobs(cpu=None, memory=None):
    cpu=cpu if cpu is not None else (len(os.sched_getaffinity(0)) if hasattr(os,'sched_getaffinity') else os.cpu_count())
    if memory is None:
        try:
            line=next((ln for ln in Path('/proc/meminfo').read_text().splitlines()
                       if ln.startswith('MemAvailable:')), '')
            memory=int(line.split()[1])*1024 if line else 4*1024**3
        except (OSError,ValueError,IndexError):
            memory=4*1024**3
    return min(8,max(1,(cpu or 1)-1),max(1,memory//(2*1024**3)))


def sync():
    SDK.parent.mkdir(exist_ok=True, parents=True)
    if not DEPOT.exists():
        run('git', 'init', DEPOT, cwd=WORK)
        run('git', 'fetch', '--depth', '1', 'https://chromium.googlesource.com/chromium/tools/depot_tools.git',
            DEPOT_REV, cwd=DEPOT)
        run('git', 'checkout', '--detach', 'FETCH_HEAD', cwd=DEPOT)
    if subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=DEPOT, text=True).strip() != DEPOT_REV:
        raise RuntimeError('Unexpected depot_tools version')
    config = SDK.parent / '.gclient'
    if config.exists() and config.read_text().strip() != CONFIG.strip():
        raise RuntimeError('Unrecognized gclient configuration')
    config.write_text(CONFIG)
    run(DEPOT / 'gclient', 'sync', '-j', '6', '--no-history', '-r', 'sdk@' + DART, cwd=SDK.parent)


@contextmanager
def temporary_build_rules(src,original,patched):
    if linked(src) or src.read_bytes()!=original:
        raise ValueError('Unexpected Dart build rules before compilation')
    def put(data):
        with tempfile.NamedTemporaryFile(dir=src.parent,delete=False) as output:
            output.write(data);temp=Path(output.name)
        try:
            shutil.copymode(src,temp)
            os.replace(temp,src)
        finally:
            temp.unlink(missing_ok=True)
    put(patched)
    try:
        yield
    finally:
        if linked(src) or src.read_bytes()!=patched:
            raise ValueError('Dart rules changed during compilation; preserving current contents')
        put(original)


def compiler(target, arch, jobs):
    # Keep the host toolchain on Linux while selecting the target OS in the
    # Dart VM. Based on the approach used by omarchy-apple-dev's Flutter bridge.
    src = SDK / 'runtime/BUILD.gn'
    original = subprocess.check_output(['git', 'show', 'HEAD:runtime/BUILD.gn'], cwd=SDK)
    if hashlib.sha256(original).hexdigest() != BUILD_SHA:
        raise RuntimeError('Unexpected Dart build rules')
    rule = b'config("dart_os_config") {\n  defines = []\n\n  if (target_os == "android") {'
    if original.count(rule) != 1:
        raise RuntimeError('Cannot identify Dart target config')
    new = original.replace(rule, b'''declare_args() {
  avs_apple_target = ""
}
config("dart_os_config") {
  defines = []
  if (avs_apple_target == "ios" || avs_apple_target == "macos") {
    defines += [ "DART_TARGET_OS_MACOS" ]
    if (avs_apple_target == "ios") {
      defines += [ "DART_TARGET_OS_MACOS_IOS" ]
    }
  } else if (target_os == "android") {''')
    if linked(src) or src.read_bytes() != original:
        raise RuntimeError('Dart checkout already has different local changes')
    key = f'{target}-{arch}'
    dest = WORK / DART / key / 'gen_snapshot'
    digest = dest.with_suffix('.sha256')
    if linked(dest.parent) or linked(dest) or linked(digest):
        raise ValueError('Linked Apple compiler cache')
    if dest.is_file() and digest.is_file() and sha(dest) == digest.read_text().strip():
        print('[CACHE] Verified Apple Dart AOT compiler '+key,flush=True)
        return dest
    cpu = {'arm64': 'simarm64', 'x86_64': 'x64'}[arch]
    directory = SDK / 'out' / ('Product' + cpu.upper())
    with temporary_build_rules(src,original,new):
        run(sys.executable, 'tools/gn.py', '-m', 'product', '-a', cpu, f'--gn-args=avs_apple_target="{target}"')
        run(SDK / 'buildtools/ninja/ninja', '-j', str(jobs), '-C', directory, 'gen_snapshot')
    dest.parent.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=dest.parent,prefix='.compiler-') as tmp:
        staged=Path(tmp)/'gen_snapshot'
        shutil.copy2(directory/'gen_snapshot',staged)
        (Path(tmp)/'compiler.sha256').write_text(sha(staged))
        os.replace(staged,dest)
        os.replace(Path(tmp)/'compiler.sha256',digest)
    return dest


def verify_sdk_aot_inputs(directory, meta):
    return verify_sdk_output(directory, meta)


def verify_kernel_inventory(directory, meta):
    """Check the entire staged kernel before consuming any SDK receipts."""
    if linked(directory) or not directory.is_dir():
        raise ValueError("Invalid kernel directory")
    metadata = directory / 'kernel.json'
    if linked(metadata) or not metadata.is_file():
        raise ValueError("Invalid kernel metadata")
    if json.loads(metadata.read_text()) != meta:
        raise ValueError('Kernel metadata changed during AOT')
    actual = {}
    for path in directory.rglob('*'):
        if linked(path):
            raise ValueError(f"Unexpected kernel link: {path}")
        if path.is_file() and path != metadata:
            actual[path.relative_to(directory).as_posix()] = sha(path)
    if meta.get('status') != 'release-kernel-and-assets' or actual != meta.get('files') or 'app.dill' not in actual:
        raise ValueError("Kernel inventory mismatch before AOT")
    return actual


def verify_snapshot_exports(nm_output):
    # Flutter 3.50.3 AppleTestUtils.requiredSymbols, Dart 3.14 unified snapshot.
    required = {'_kDartSnapshotData', '_kDartSnapshotText'}
    exports = {line.split()[-1] for line in nm_output.splitlines() if line.split()}
    missing = sorted(required - exports)
    if missing:
        raise ValueError('Missing Dart AOT exports: ' + ', '.join(missing))


def generate(root, target, arch, binary):
    from native_asset_pre_aot import checked
    pre_aot_sha = sha(root / target / 'native-pre-aot.json')
    native = checked(root, target)
    work = root / target
    kernel = work / 'flutter_kernel/app.dill'
    metadata = kernel.parent / 'kernel.json'
    if linked(metadata):
        raise ValueError('Linked kernel metadata')
    meta = json.loads(metadata.read_text())
    verify_kernel_inventory(kernel.parent, meta)
    engine = json.loads((work / 'engine/engine.json').read_text())
    if (meta['target'] != target or engine['target'] != target or meta['engineRevision'] != REV
            or engine['revision'] != REV or meta['files']['app.dill'] != sha(kernel)):
        raise ValueError('Kernel/engine mismatch')
    sdk_inputs = verify_sdk_aot_inputs(kernel.parent, meta)
    # Flutter 3.50 snapshots app.dill. The JSON lives in the asset bundle,
    # not in gen_snapshot's arguments or embedded in the Kernel.
    minimum = '16.0' if target == 'ios' else '12.0'
    dest = work / 'aot' / arch
    dest.mkdir(parents=True, exist_ok=True)
    version = subprocess.check_output([binary, '--version'], stderr=subprocess.STDOUT, text=True).strip()
    print(version, flush=True)
    if meta['dartSdkVersion'] not in version:
        raise ValueError('Dart version mismatch')
    with tempfile.TemporaryDirectory(dir=WORK) as tmp:
        tmp = Path(tmp)
        dylib = tmp / 'App'
        run(binary, '--deterministic', '--snapshot_kind=app-aot-macho-dylib',
            '--macho=' + str(dylib), '--macho-object=' + str(tmp / 'app.o'),
            '--macho-min-os-version=' + minimum,
            '--macho-rpath=@executable_path/Frameworks,@loader_path/Frameworks',
            '--macho-install-name=@rpath/App.framework/App', kernel, cwd=tmp)
        verify_kernel_inventory(kernel.parent, meta)
        if verify_sdk_aot_inputs(kernel.parent, meta) != sdk_inputs:
            raise ValueError("SDK inputs changed during AOT")
        slices = verify_macho(dylib.read_bytes(), target, [arch])
        if slices[arch] != minimum:
            raise ValueError(f'Incorrect minimum OS: {slices}')
        symbols = subprocess.check_output(['llvm-nm', '-gU', dylib], text=True)
        verify_snapshot_exports(symbols)
        if checked(root, target) != native or sha(work / 'native-pre-aot.json') != pre_aot_sha:
            raise ValueError('Native assets changed during AOT')
        framework = dest / 'App.framework'
        framework.mkdir(exist_ok=True)
        shutil.copyfile(dylib, framework / 'App')
        if (tmp / 'app.o').exists():
            shutil.copyfile(tmp / 'app.o', dest / 'app.o')
        info = dict(target=target, architecture=arch, minimumOS=minimum, dart=DART,
                    engine=REV, genSnapshot=version, compilerSHA256=sha(binary),
                    kernelSHA256=sha(kernel), sdkInputsVerified=sdk_inputs, nativePreAotSHA256=pre_aot_sha,
                    nativeAssetsMode=native['nativeAssetsMode'], nativeManifestFile=MANIFEST_FILE,
                    nativeManifestSHA256=native['officialManifestSHA256'],
                    nativeManifestOfficial=native['officialManifest'], sha256=sha(dylib),
                    signed=False, runtimeVerified=False)
        (dest / 'aot.json').write_text(json.dumps(info, indent=2) + '\n')
        print('[PASS] Apple AOT', target, arch, info['sha256'], flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('output', type=Path)
    p.add_argument('--sync', action='store_true')
    p.add_argument('--target', choices=['ios', 'macos', 'intel'])
    p.add_argument('--jobs', type=int, default=None)
    args = p.parse_args()
    os.environ['DEPOT_TOOLS_UPDATE']='0'
    if (TC / 'flutter/bin/cache/dart-sdk/revision').read_text().strip() != DART:
        raise ValueError('Wrong Flutter Dart SDK')
    permitted=safe_jobs()
    if args.jobs is not None and args.jobs < 1:
        p.error('--jobs must be positive')
    jobs=min(permitted,args.jobs) if args.jobs is not None else permitted
    failed = False
    for index,name in enumerate([args.target] if args.target else ['ios', 'macos', 'intel']):
        target, arch = ('macos', 'x86_64') if name == 'intel' else (name, 'arm64')
        try:
            with dart_cache_lock():
                if args.sync and index==0:
                    sync_cached()
                else:
                    select_checkout(False)
                old_path=os.environ['PATH']
                try:
                    os.environ['PATH']=str(DEPOT)+':'+old_path
                    binary=compiler(target,arch,jobs)
                finally:
                    os.environ['PATH']=old_path
            generate(args.output.resolve(),target,arch,binary)
        except (subprocess.CalledProcessError, ValueError, OSError, RuntimeError) as exc:
            print('[STOP]', target, arch, exc, file=sys.stderr, flush=True)
            failed = True
    return int(failed)


if __name__ == '__main__':
    sys.exit(main())
