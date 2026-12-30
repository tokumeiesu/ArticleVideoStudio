"""Bind the Flutter Apple asset map and native binaries to this kernel; never embed YAML."""
import json, shutil, sys
from pathlib import Path
import dart_linux, native_hooks, native_asset_stage, native_asset_runtime, sdk_probe
from engine import sha
from apple_assets import (MANIFEST_FILE, expected_manifest, read_json, stage_prebuilt_runtime,
                          verify_sdk_output)
from aot import verify_kernel_inventory


def verify_hook_coverage(declared, markers):
    """Reject partial or unexpected hook staging before compiling native code."""
    if not isinstance(declared, list) or any(not isinstance(x, str) or not x for x in declared):
        raise ValueError('Invalid kernel hook declarations')
    names = [p.name.removesuffix('.native-hook') for p in markers]
    if len(set(declared)) != len(declared) or len(set(names)) != len(names):
        raise ValueError('Duplicate native hook declaration')
    missing, unexpected = set(declared) - set(names), set(names) - set(declared)
    if missing or unexpected:
        raise ValueError(f'Native hook coverage mismatch: missing={sorted(missing)}, unexpected={sorted(unexpected)}')


def prepare(root, target):
    work = root / target
    receipt = work / 'native-pre-aot.json'
    receipt.unlink(missing_ok=True)
    kernel = work / 'flutter_kernel/app.dill'
    meta = read_json(kernel.with_name('kernel.json'))
    verify_kernel_inventory(kernel.parent, meta)
    verify_sdk_output(kernel.parent, meta)
    if meta['target'] != target or sha(kernel) != meta['files']['app.dill']:
        raise ValueError('Kernel receipt mismatch')
    markers = sorted((work / 'pub-native').glob('*.native-hook'))
    verify_hook_coverage(meta.get('pendingNativeCodeHooks', []), markers)
    result = dict(target=target, kernelSHA256=sha(kernel), runtime=None, officialManifest=False,
                  kernelMetadataSHA256=sha(kernel.with_name('kernel.json')),
                  nativeAssetsMode=meta['nativeAssetsMode'])
    if meta['nativeAssetsMode'] == 'sdk' or not markers:
        runtime = stage_prebuilt_runtime(work, meta)
        result.update(runtime=runtime.relative_to(root).as_posix(), runtimeSHA256=sha(runtime))
    else:
        sdk_probe.setup_path()
        sdk = json.loads((root / 'sdk-probe.json').read_text())
        selected = sdk['targets'][target]
        if selected['status'] != 'PASS': raise ValueError('SDK not ready')
        dart = dart_linux.ensure(root, target)
        ar = shutil.which('llvm-ar')
        if not ar: raise ValueError('llvm-ar required')
        indexes = []
        evidence = {}
        from concurrent.futures import ThreadPoolExecutor
        def hooks(arch):
            return native_hooks.run_hooks(root,target,arch,dart,selected['sdk']['path'],sdk['clang']['path'],sdk['ld64_lld']['path'],ar)
        arches=['arm64'] if target=='ios' else ['arm64','x86_64']
        with ThreadPoolExecutor(max_workers=len(arches)) as pool:
            finished=list(pool.map(hooks,arches))
        for hook in finished:
            index = native_asset_stage.stage(root,hook)
            indexes.append(index)
            for path in (hook, index):
                evidence[path.relative_to(root).as_posix()] = sha(path)
            for record in json.loads(hook.read_text())["packages"].values():
                path = root / record["output"]
                if sha(path) != record["sha256"]: raise ValueError("Hook output changed")
                evidence[path.relative_to(root).as_posix()] = sha(path)
        verify_receipt_coverage(root, target, meta.get('pendingNativeCodeHooks', []), evidence)
        runtime = native_asset_runtime.build(root,target,indexes)
        result.update(runtime=runtime.relative_to(root).as_posix(), runtimeSHA256=sha(runtime), hookEvidence=evidence)
    receipt.write_text(json.dumps(result,indent=2))
    return receipt


def verify_hook_evidence(root, target, evidence):
    if not isinstance(evidence, dict) or not evidence:
        raise ValueError('Missing hook evidence')
    base = (root / target / 'native-hooks').resolve()
    for name, digest in evidence.items():
        path = (root / name).resolve(strict=True)
        if not path.is_relative_to(base) or not path.is_file() or sha(path) != digest:
            raise ValueError('Hook evidence mismatch: ' + name)


def verify_receipt_coverage(root, target, declared, evidence):
    """Bind raw hook receipts to the kernel's package and architecture requirements."""
    arches = ['arm64'] if target == 'ios' else ['arm64', 'x86_64']
    for arch in arches:
        path = root / target / 'native-hooks' / arch / 'receipt.json'
        key = path.relative_to(root).as_posix()
        if key not in evidence or sha(path) != evidence[key]:
            raise ValueError('Missing or changed architecture hook receipt: ' + arch)
        record = read_json(path)
        if record.get('target') != target or record.get('arch') != arch:
            raise ValueError('Hook receipt target mismatch: ' + arch)
        packages = record.get('packages')
        if not isinstance(packages, dict) or set(packages) != set(declared):
            raise ValueError('Hook receipt package coverage mismatch: ' + arch)
        for name, item in packages.items():
            output = (root / item['output']).resolve(strict=True)
            expected = (path.parent / name / 'output.json').resolve()
            if output != expected or evidence.get(output.relative_to(root).as_posix()) != item['sha256'] or sha(output) != item['sha256']:
                raise ValueError('Hook output receipt mismatch: ' + name)


def prepared(root, target):
    work = root / target
    kernel = work / 'flutter_kernel'
    data = read_json(work / 'native-pre-aot.json')
    meta = read_json(kernel / 'kernel.json')
    if (data.get('target') != target or meta.get('target') != target
            or data.get('kernelSHA256') != sha(kernel / 'app.dill')
            or data.get('kernelMetadataSHA256') != sha(kernel / 'kernel.json')):
        raise ValueError('Stale pre-AOT native asset receipt')
    verify_kernel_inventory(kernel, meta)
    verify_sdk_output(kernel, meta)
    if data['nativeAssetsMode'] == 'wsl' and meta['pendingNativeCodeHooks']:
        verify_hook_evidence(root, target, data.get('hookEvidence'))
        verify_receipt_coverage(root, target, meta['pendingNativeCodeHooks'], data['hookEvidence'])
    return data, meta, expected_manifest(root, target, data, meta)


def checked(root, target):
    data, meta, expected = prepared(root, target)
    manifest = root / target / MANIFEST_FILE
    if (data.get('officialManifest') is not True or data.get('officialManifestFile') != MANIFEST_FILE
            or read_json(manifest) != expected or sha(manifest) != data.get('officialManifestSHA256')):
        raise ValueError('Missing or stale SDK native asset manifest')
    if data['nativeAssetsMode'] == 'sdk' and sha(manifest) != meta['files'][MANIFEST_FILE]:
        raise ValueError('InstallCodeAssets manifest was replaced')
    return data


if __name__ == '__main__':
    import fcntl
    root=Path(sys.argv[1]).resolve()
    target=sys.argv[2]
    if target not in ('ios','macos'):raise ValueError(target)
    with (root/target/'.native-assets.lock').open('a+b') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        # A retry in the same job may reuse only the verified hook inputs,
        # binaries, asset map and matching kernel. New builds use a new root.
        try:
            prepared(root,target)
        except (OSError,ValueError,KeyError,TypeError):
            prepare(root,target)
        else:
            print('[CACHE] Verified native hook inputs and results:',target)
