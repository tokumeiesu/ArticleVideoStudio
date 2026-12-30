"""Materialize the selected authoritative Flutter native_assets.json on Windows."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from apple_assets import ARCHES, MANIFEST_FILE, read_json, linked
from flutter_kernel import DART, HERE, CACHE, sha256
from native_asset_pre_aot import prepared, checked


def wsl_rows(root, target, expected):
    """Only reviewed build hooks run in WSL; no unsupported link/data output."""
    rows = []
    if not expected['native-assets']:
        return rows
    for cpu in ARCHES[target]:
        arch = 'x64' if cpu == 'x86_64' else cpu
        mapping = expected['native-assets'][target + '_' + arch]
        receipt = read_json(root / target / 'native-hooks' / cpu / 'receipt.json')
        seen = set()
        for package, item in sorted(receipt['packages'].items()):
            raw = read_json(root / item['output'])
            if raw.get('assets_for_linking') or raw.get('assets', []) != item['assets']:
                raise ValueError('Unresolved or changed hook output: ' + package)
            for code in item['assets']:
                encoded = code['encoding']
                ident = encoded['id']
                if (code['type'] != 'code_assets/code' or not ident.startswith('package:' + package + '/')
                        or ident not in mapping or ident in seen
                        or encoded['link_mode']['type'] != 'dynamic_loading_bundle'):
                    raise ValueError('Invalid WSL native asset: ' + ident)
                seen.add(ident)
                relative = mapping[ident][1].removeprefix('@rpath/')
                # Windows must never reinterpret a Linux file name as an asset URI.
                binary = root / target / 'native-runtime' / 'Frameworks' / relative
                rows.append(dict(asset=dict(code, encoding=dict(encoded, file=str(binary))),
                                 os=target, arch=arch, bundlePath=relative))
        if seen != set(mapping):
            raise ValueError('Hook IDs do not cover runtime: ' + arch)
    return rows


def build(root, target):
    work = root / target
    receipt = work / 'native-pre-aot.json'
    original = sha256(receipt)
    data, kernel, expected = prepared(root, target)
    version = read_json(CACHE / 'flutter.version.json')
    for key in ('engineRevision', 'dartSdkVersion', 'frameworkVersion'):
        if version[key] != kernel[key]:
            raise ValueError('Flutter SDK revision mismatch: ' + key)
    dest = work / MANIFEST_FILE
    if linked(dest):
        raise ValueError('Unexpected linked SDK manifest')
    with tempfile.TemporaryDirectory(dir=work) as tmp:
        tmp = Path(tmp)
        out = tmp / MANIFEST_FILE
        if data['nativeAssetsMode'] == 'sdk':
            shutil.copyfile(work / 'flutter_kernel' / MANIFEST_FILE, out)
            if sha256(out) != kernel['files'][MANIFEST_FILE]:
                raise ValueError('SDK manifest changed during copy')
        else:
            inp = tmp / 'verified-assets.json'
            inp.write_text(json.dumps(wsl_rows(root, target, expected)), encoding='utf8')
            subprocess.run([*DART, HERE / 'native_manifest_sdk.dart', inp, out], check=True)
        if read_json(out) != expected:
            raise ValueError('Flutter SDK manifest round-trip mismatch')
        if sha256(receipt) != original or prepared(root, target) != (data, kernel, expected):
            raise ValueError('Native inputs changed during SDK serialization')
        data.update(officialManifest=True, officialManifestFile=MANIFEST_FILE,
                    officialManifestSHA256=sha256(out))
        updated = tmp / receipt.name
        updated.write_text(json.dumps(data, indent=2), encoding='utf8')
        out.replace(dest)
        updated.replace(receipt)
    checked(root, target)
    print('[PASS]', target, data['nativeAssetsMode'], MANIFEST_FILE,
          '-> flutter_assets/NativeAssetsManifest.json', data['officialManifestSHA256'])


if __name__ == '__main__':
    build(Path(sys.argv[1]).resolve(), sys.argv[2])

