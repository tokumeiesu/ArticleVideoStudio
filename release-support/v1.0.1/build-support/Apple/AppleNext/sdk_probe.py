"""Check the AVS Manager's WSL Apple tools without installing or signing anything.

Run from Windows: python -B AppleNext/sdk_probe.py OUTPUT --distro Ubuntu
The linked executables live only in a temporary WSL directory.
"""

import argparse
import contextlib
import hashlib
import json
import os
from pathlib import Path
import platform
import plistlib
import shutil
import struct
import subprocess
import sys
import tempfile


MANAGER = Path(__file__).resolve().parents[4] / 'UniversalManager'
MAC_SDK = Path('Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk')
TARGETS = {
    'ios': ('arm64-apple-ios16.0', 2, 'UIKit'),
    'macos': ('arm64-apple-macos12.0', 1, 'AppKit'),
}


def foundation():
    current = json.loads((MANAGER / 'current.json').read_text(encoding='utf-8-sig'))
    kit = MANAGER / 'Releases' / f"{current['sequence']}-{current['version']}" / 'AppleKit'
    sys.path.insert(0, str(kit))
    import ios_linux_bridge
    import ipa_guard
    return ios_linux_bridge, ipa_guard


def run(*args, **kwargs):
    cmd = list(map(str, args))
    print('>', *cmd, file=sys.stderr)
    proc = subprocess.run(cmd, capture_output=True, timeout=90, **kwargs)
    out = proc.stdout.decode('utf-8-sig', 'replace').strip()
    err = proc.stderr.decode('utf-8-sig', 'replace').strip()
    if err:
        print(err, file=sys.stderr)
    if proc.returncode:
        raise RuntimeError(f'{cmd[0]} exited {proc.returncode}: {err or out}')
    return out


def swift_resources(sdk):
    sdk=Path(sdk)
    resource=sdk.parents[4]/'Toolchains/XcodeDefault.xctoolchain/usr/lib/swift'
    shims=sdk/'usr/lib/swift/shims'
    if not resource.is_dir() or not (shims/'module.modulemap').is_file():
        raise ValueError('Missing Darwin Swift resources: '+str(sdk))
    return ['-resource-dir',str(resource),'-I',str(shims)]

def setup_path():
    swift = Path.home() / '.local/share/avs-apple-local/swift'
    bins = [swift / '6.4.3/usr/bin', Path.home() / '.local/share/swiftly/bin',
            Path.home() / '.swiftly/bin', Path.home() / '.local/bin', Path('/usr/local/swift/usr/bin')]
    active = swift / 'active-bin'
    if active.is_file():
        bins.insert(0, Path(active.read_text().strip()))
    bins.extend(Path(p) for p in os.get_exec_path())
    os.environ['PATH'] = os.pathsep.join(str(p) for p in bins if p.is_absolute()
                                        and not str(p).startswith('/mnt/') and ':' not in str(p))


def find_xtool():
    name = f'xtool-{platform.machine()}.AppImage'
    path = MANAGER / 'Toolchains/AppleLocal/xtool/1.24.0' / name
    if not path.is_file():
        raise FileNotFoundError(f'Missing Manager xtool: {path}')
    with path.open('rb') as f:
        if hashlib.file_digest(f, 'sha256').hexdigest() != Path(str(path) + '.sha256').read_text().strip():
            raise ValueError('Manager xtool checksum mismatch')
    return str(path)


def find_linker(bundle=None):
    # Swift's Linux ld64.lld may print a version while rejecting both Apple platforms.
    paths = [Path('/usr/bin/ld64.lld')]
    if bundle:
        paths.insert(0, bundle / 'toolset/bin/ld64.lld')
    return next((str(p) for p in paths if p.is_file() and os.access(p, os.X_OK)), shutil.which('ld64.lld'))


def check_macho(path, target, guard):
    """Require one LC_BUILD_VERSION for a thin ARM64 executable of this platform."""
    data = path.read_bytes()
    magic, cpu, subtype, kind, count, size, _, _ = struct.unpack_from('<8I', data)
    if ((magic, cpu, subtype & 0xffffff, kind) != (0xfeedfacf, 0x100000c, 0, 2)
            or not 0 < count <= 4096 or 32 + size > len(data)):
        raise ValueError('Expected a thin ARM64 executable')
    off, platforms = 32, []
    for _ in range(count):
        cmd, length = struct.unpack_from('<II', data, off)
        if length < 8 or length % 8 or off + length > 32 + size:
            raise ValueError('Invalid Mach-O load command')
        if cmd == 0x32:
            if length < 24:
                raise ValueError('Truncated LC_BUILD_VERSION')
            platforms.append(struct.unpack_from('<I', data, off + 8)[0])
        off += length
    if off != 32 + size or platforms != [TARGETS[target][1]]:
        raise ValueError(f'Expected {target} device executable, got Mach-O platforms {platforms}')
    if target == 'ios':
        with path.open('rb') as f:
            guard.device_macho(f)
    return {'cpu': 'arm64', 'platform': platforms[0], 'sha256': hashlib.sha256(data).hexdigest()}


def check_sdk(target, bundle, bridge):
    if target == 'ios':
        bridge.link_inputs(bundle)
        root = bundle / bridge.SDK_REL.parent
    else:
        root = bundle / MAC_SDK
        for rel in ('usr/lib/libSystem.tbd', 'System/Library/Frameworks/Foundation.framework/Foundation.tbd',
                    'System/Library/Frameworks/AppKit.framework/AppKit.tbd'):
            if not (root / rel).is_file() or not (root / rel).stat().st_size:
                raise FileNotFoundError(f'Missing macOS linker stub: {root / rel}')
    settings = plistlib.loads((root / 'SDKSettings.plist').read_bytes())
    return {'path': str(root), 'version': str(settings['Version'])}


def link(target, sdk, clang, linker, work, guard):
    triple, _, framework = TARGETS[target]
    src, binary = work / f'{target}.c', work / target
    # Require a real application entry point from the target's UI framework.
    call = 'UIApplicationMain(argc, argv, 0, 0)' if target == 'ios' else 'NSApplicationMain(argc, argv)'
    src.write_text('extern int UIApplicationMain(int, char **, void *, void *);\n'
                   'extern int NSApplicationMain(int, char **);\n'
                   f'int main(int argc, char **argv) {{ return {call}; }}\n')
    # Linux Clang's Darwin driver may omit -platform_version for a custom linker.
    # Link explicitly with the same deployment target and the selected SDK version.
    obj = work / f'{target}.o'
    minimum = triple.removeprefix(f'arm64-apple-{target}')
    run(clang, '-target', triple, '-isysroot', sdk['path'], '-c', src, '-o', obj, cwd=work)
    run(linker, '-arch', 'arm64', '-platform_version', target, minimum, sdk['version'],
        '-syslibroot', sdk['path'], obj, '-lSystem', '-framework', 'Foundation',
        '-framework', framework, '-o', binary, cwd=work)
    return check_macho(binary, target, guard)


def probe(work):
    bridge, guard = foundation()
    import swift_setup
    setup_path()
    report = {'errors': [], 'targets': {}, 'xtool': {}, 'apple_kit': str(bridge.__file__)}

    def check(label, fn):
        try:
            value = fn()
            tag = 'INFO' if value is None or label == 'xtool sdk status' else 'PASS'
            print(f'[{tag}] {label}: {value}', file=sys.stderr)
            return value
        except (OSError, ValueError, RuntimeError, KeyError, struct.error, subprocess.SubprocessError) as exc:
            report['errors'].append(f'{label}: {exc}')
            print('[STOP]', report['errors'][-1], file=sys.stderr)
            return None

    def tool(name, path=None):
        exe = path or shutil.which(name)
        if not exe:
            raise FileNotFoundError(f'{name} not found in WSL')
        version = run(exe, '--version', cwd=work)
        return {'path': str(exe), 'version': version.splitlines()[0] if version else ''}

    os.environ['APPIMAGE_EXTRACT_AND_RUN'] = '1'
    xtool = check('xtool', find_xtool)
    if xtool:
        report['xtool'] = check('xtool version', lambda: tool('xtool', xtool)) or {}
        report['xtool']['sdk_status'] = check('xtool sdk status', lambda: run(xtool, 'sdk', 'status', cwd=work))
    report['swift'] = check('Swift', lambda: tool('swift'))
    if report['swift']:
        swift_bin = check('Swift host compile/link/run', lambda: swift_setup.probe(
            swift_setup.existing_bin() or Path(report['swift']['path']).parent))
        report['swift']['host_verified'] = swift_bin is not None
        if swift_bin:
            os.environ['PATH'] = str(swift_bin) + os.pathsep + os.environ['PATH']
    report['clang'] = check('Clang', lambda: tool('clang'))
    selected = check('Darwin SDK', lambda: bridge.selected_sdk(xtool, work))
    bundle = selected[0] if selected else None
    if selected:
        report['darwin_sdk'] = {'path': str(bundle), 'ios_version': selected[1],
                                'settings_sha256': selected[2]}
    else:
        report['darwin_sdk'] = None
        # A missing iPhoneOS SDK must not hide a usable macOS SDK.
        status = report['xtool'].get('sdk_status')
        if status and 'Darwin SDK is installed' in status:
            bundle = check('Darwin bundle location', lambda: bridge.sdk_status_path(status))
    report['ld64_lld'] = check('ld64.lld', lambda: tool('ld64.lld', find_linker(bundle)))
    for target, (triple, _, _) in TARGETS.items():
        result = report['targets'][target] = {'status': 'STOP', 'target': triple, 'sdk': None}
        if not bundle or (target == 'ios' and not selected):
            result['error'] = 'No validated Darwin SDK'
            continue
        sdk = result['sdk'] = check(f'{target} SDK', lambda: check_sdk(target, bundle, bridge))
        if not sdk:
            result['error'] = report['errors'][-1]
        elif not report['clang'] or not report['ld64_lld']:
            result['error'] = 'Clang or ld64.lld unavailable'
        else:
            result['macho'] = check(f'{target} link', lambda: link(
                target, sdk, report['clang']['path'], report['ld64_lld']['path'], work, guard))
            if result['macho']:
                result['status'] = 'PASS'
            else:
                result['error'] = report['errors'][-1]
    return report


def main():
    if sys.argv[1:] == ['--wsl-worker']:
        with tempfile.TemporaryDirectory(prefix='avs-next-sdk-') as tmp, contextlib.redirect_stdout(sys.stderr):
            report = probe(Path(tmp))
        print(json.dumps(report))
        return 0
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--distro', default='Ubuntu')
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    with (out / 'sdk-probe.log').open('w', encoding='utf-8') as log, contextlib.redirect_stderr(log):
        try:
            wsl = ['wsl.exe', '-d', args.distro, '--exec']
            script = run(*wsl, 'wslpath', '-a', '-u', Path(__file__).resolve())
            report = json.loads(run(*wsl, 'python3', '-I', '-B', script, '--wsl-worker'))
        except (OSError, RuntimeError, ValueError, subprocess.SubprocessError) as exc:
            print('[STOP]', exc, file=log)
            report = {'errors': [str(exc)], 'targets': {t: {'status': 'STOP'} for t in TARGETS}}
    ok = not report['errors'] and all(report['targets'][t]['status'] == 'PASS' for t in TARGETS)
    report.update(status='PASS' if ok else 'STOP', distro=args.distro, scope='sdk-and-arm64-link-probe')
    dest = out / 'sdk-probe.json'
    dest.write_text(json.dumps(report, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f"[{report['status']}] {dest}")
    for err in report['errors']:
        print(err)
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
