"""WSL build of the staged avs_native C and Objective-C sources.

Without the Darwin SDK, only the two portable iOS C files are compiled as a
diagnostic. Those objects are kept outside the library build and never reused.
"""

import argparse
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import zipfile

if __package__:
    from . import engine, rust_archive, sdk_probe
else:
    import engine
    import rust_archive
    import sdk_probe


CPUS = {'arm64': 0x0100000C, 'x86_64': 0x01000007}
ARCHS = {'ios': ('arm64',), 'macos': ('arm64', 'x86_64')}
PORTABLE = ('AvsPublication371.c', 'AvsRtmp370.c')


def prepare_headers(out, target, work):
    """Read only headers and module maps, flattening macOS's Versions/A layout."""
    dest = out / target / 'engine'
    meta = json.loads((dest / 'engine.json').read_text())
    name = engine.SOURCES[target][-1]
    archive = dest / f'{name}.framework.zip'
    if (meta['target'] != target or meta['revision'] != engine.REV or
            meta['package'] != archive.name or engine.sha(archive) != meta['sha256']):
        raise ValueError(f'Flutter framework mismatch: {archive}')
    prefix = name + '.framework/' + ('Versions/A/' if target == 'macos' else '')
    fw = work / f'{name}.framework'
    with zipfile.ZipFile(archive) as z:
        engine.verify_macho(z.read(prefix + name), target, ARCHS[target])
        for entry in z.infolist():
            if not entry.filename.startswith(prefix) or entry.is_dir():
                continue
            rel = Path(entry.filename[len(prefix):])
            if '..' in rel.parts or rel.parts[0] not in ('Headers', 'Modules'):
                continue
            (fw / rel).parent.mkdir(parents=True, exist_ok=True)
            with (fw / rel).open('xb') as f:
                f.write(z.read(entry))
    if not (fw / 'Headers' / (name + '.h')).is_file():
        raise FileNotFoundError(f'Missing {name} header')
    return meta['sha256']


def compile_object(src, target, arch, work, flags):
    triple, platform, _ = sdk_probe.TARGETS[target]
    triple = triple.replace('arm64', arch)
    obj = work / (src.stem + '.o')
    objc = ['-fobjc-arc', '-fblocks', '-fmodules', '-fmodules-cache-path=' + str(work / 'modules')]
    sdk_probe.run('clang', '-target', triple, '-std=gnu11', '-O2', *flags,
                  *(objc if src.suffix == '.m' else []), '-c', src, '-o', obj, cwd=work)
    data = obj.read_bytes()
    version, _ = rust_archive._object(data, 0, len(data), CPUS[arch], platform)
    if version != triple.removeprefix(f'{arch}-apple-{target}') + '.0':
        raise ValueError(f'Wrong deployment version {version} for {triple}')
    return obj


def publish(path, out, dest):
    dest.mkdir(parents=True, exist_ok=True)
    final = dest / path.name
    with tempfile.TemporaryDirectory(dir=dest) as tmp:
        staged = Path(tmp) / path.name
        shutil.copyfile(path, staged)
        digest = engine.sha(staged)
        if digest != engine.sha(path):
            raise ValueError(f'Copy failed verification: {final}')
        os.replace(staged, final)
    return {'path': str(final.relative_to(out)), 'sha256': digest, 'bytes': final.stat().st_size}


def preflight(out, classes, work):
    include = out / 'rust-tools/ziglang/lib/libc/include/any-macos-any'
    if not (include / 'stdlib.h').is_file():
        raise FileNotFoundError(f'Missing Zig Darwin headers: {include}')
    work.mkdir()
    flags = ['-nostdlibinc', '-isystem', include]
    result = []
    for name in PORTABLE:
        obj = compile_object(classes / name, 'ios', 'arm64', work, flags)
        result.append(publish(obj, out, out / 'ios/native-preflight'))
    return {'status': 'PASS', 'target': 'arm64-apple-ios16.0', 'diagnostic_only': True,
            'headers': str(include.relative_to(out)), 'objects': result}


def archive(objects, work):
    lib = work / 'libavs_native.a'
    sdk_probe.run('llvm-ar', '--format=darwin', 'rcsD', lib, *objects, cwd=work)
    data = lib.read_bytes()
    members = list(rust_archive._members(data))
    if [m[0] for m in members] != [p.name for p in objects]:
        raise ValueError('Native plugin archive members differ from the compiled sources')
    for (_, start, end), path in zip(members, objects):
        if not data[start:end].startswith(path.read_bytes()):
            raise ValueError(f'Native plugin archive content mismatch: {path}')
    return lib


def build(out, target, sources, sdk, work):
    result = {}
    for arch in ARCHS[target]:
        folder = work / arch
        folder.mkdir()
        flags = ['-isysroot', sdk['path'], '-F', work]
        objects = [compile_object(p, target, arch, folder, flags) for p in sources]
        lib = archive(objects, folder)
        result[arch] = publish(lib, out, out / target / 'native-plugin' / arch)
    return result


def same_run_probe(out, expected_sha):
    path=out/'sdk-probe.json'
    if path.is_symlink() or engine.sha(path)!=expected_sha:
        raise ValueError('Apple SDK probe receipt changed')
    data=json.loads(path.read_text(encoding='utf8'))
    if data.get('status')!='PASS' or data.get('scope')!='sdk-and-arm64-link-probe':
        raise ValueError('Expected a successful SDK probe from this build')
    bridge,_=sdk_probe.foundation()
    bundle=Path(data['darwin_sdk']['path']).resolve(strict=True)
    if engine.sha(bundle/bridge.SDK_REL)!=data['darwin_sdk']['settings_sha256']:
        raise ValueError('Darwin SDK settings changed after link probe')
    tools=[]
    for name in ('clang','ld64_lld'):
        path=Path(data[name]['path'])
        if not path.is_absolute() or not path.is_file() or not os.access(path,os.X_OK):
            raise ValueError('Invalid SDK probe tool: '+name)
        tools.append(path)
    for target in ARCHS:
        row=data['targets'][target]
        if (row.get('status')!='PASS' or row.get('target')!=sdk_probe.TARGETS[target][0]
                or row.get('sdk')!=sdk_probe.check_sdk(target,bundle,bridge)):
            raise ValueError('Apple SDK changed after link probe: '+target)
    sdk_probe.setup_path()
    os.environ['PATH']=str(tools[0].parent)+os.pathsep+os.environ['PATH']
    print('[PASS] Reused same-build Apple SDK link probe (SDK inputs checked)',flush=True)
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--probe-sha256', help='Use the already validated probe from this build only')
    args=parser.parse_args()
    out = args.output.resolve()
    report = {'status': 'STOP', 'targets': {}, 'scope': 'avs_native C/Objective-C only'}
    with tempfile.TemporaryDirectory(prefix='avs-plugin-') as tmp:
        root = Path(tmp)
        try:
            if args.probe_sha256:
                probe=same_run_probe(out,args.probe_sha256)
            else:
                scratch=root/'sdk-probe'
                scratch.mkdir()
                probe = sdk_probe.probe(scratch)
        except Exception as exc:
            probe = {'errors': [str(exc)], 'targets': {}}
        report['probe_errors'] = probe['errors']
        for target in ARCHS:
            work = root / target
            work.mkdir()
            classes = out / target / 'avs_native' / target / 'Classes'
            sources = sorted(p for p in classes.iterdir() if p.suffix in ('.m', '.c')) if classes.is_dir() else []
            record = report['targets'][target] = {'status': 'STOP', 'sources': [p.name for p in sources]}
            selected = probe['targets'].get(target, {})
            if target == 'ios' and not selected.get('sdk'):
                try:
                    record['preflight'] = preflight(out, classes, work / 'diagnostic')
                except Exception as exc:
                    record['preflight'] = {'status': 'STOP', 'error': str(exc)}
            try:
                if not sources:
                    raise FileNotFoundError(f'Missing avs_native sources: {classes}')
                record['engine_sha256'] = prepare_headers(out, target, work)
                if selected.get('status') != 'PASS':
                    raise RuntimeError(selected.get('error', 'SDK probe failed'))
                record['sdk'] = selected['sdk']
                record['libraries'] = build(out, target, sources, selected['sdk'], work)
                record['status'] = 'PASS'
            except Exception as exc:
                record['error'] = str(exc)
            print(f"[{record['status']}] {target} avs_native: {record.get('error', 'compiled')}")
    if all(x['status'] == 'PASS' for x in report['targets'].values()):
        report['status'] = 'PASS'
    (out / 'native-plugin.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    return 0 if report['status'] == 'PASS' else 1


if __name__ == '__main__':
    sys.exit(main())
