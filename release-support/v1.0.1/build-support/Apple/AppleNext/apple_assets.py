"""Flutter 3.50 release contract: app.dill goes to AOT; JSON goes to flutter_assets.

SDK mode installs with Flutter on the build host. In Windows + WSL mode only
reviewed build-only packages run under WSL; the Windows SDK encodes their
verified target locations. Never merge two competing code-asset inventories.
"""
import json
from pathlib import Path
import plistlib
import re
import shutil
import struct
import tempfile

from engine import sha, verify_macho
from native_asset_paths import parse_paths

USAGE_FILE = 'recorded_uses.json'
HOOK_FILE = 'link_hooks_result.json'
MANIFEST_FILE = 'native_assets.json'
BUNDLE_FILE = 'NativeAssetsManifest.json'
ASSET_FILE = 'flutter_assets/' + BUNDLE_FILE
ARCHES = {'ios': ('arm64',), 'macos': ('arm64', 'x86_64')}
BUNDLE_NAME = re.compile(r'@rpath/([A-Za-z0-9_.+-]+)\.framework/\1')


def _unique(pairs):
    result = {}
    for key, val in pairs:
        if key in result:
            raise ValueError('Duplicate JSON key: ' + key)
        result[key] = val
    return result


def linked(path):
    return path.is_symlink() or (hasattr(path, 'is_junction') and path.is_junction())


def read_json(path):
    if linked(path) or not path.is_file():
        raise ValueError('Missing or linked native input: ' + str(path))
    data = json.loads(path.read_text(encoding='utf8'), object_pairs_hook=_unique)
    if not isinstance(data, dict):
        raise ValueError('Expected JSON object: ' + str(path))
    return data


def file_receipt(folder, name, producer):
    path = folder / name
    read_json(path)
    return {'path': name, 'producer': producer, 'sha256': sha(path)}


def target_keys(target):
    return {target + '_' + ('x64' if a == 'x86_64' else a) for a in ARCHES[target]}


def verify_framework(folder, name, target, install_name):
    plist = plistlib.loads((folder / 'Info.plist').read_bytes())
    if plist.get('CFBundleExecutable') != name or plist.get('CFBundlePackageType') != 'FMWK':
        raise ValueError('Native asset plist does not match the executable: ' + name)
    binary = (folder / name).read_bytes()
    verify_macho(binary, target, ARCHES[target])
    # verify_macho checked the fat-header count, sizes and platform of each slice.
    if binary[:4] == bytes.fromhex('cafebabe'):
        bounds = [struct.unpack_from('>II', binary, 16 + 20 * i) for i in range(len(ARCHES[target]))]
    else:
        bounds = [(0, len(binary))]
    for offset, size in bounds:
        identity, _ = parse_paths(binary[offset:offset + size])
        if identity != install_name:
            raise ValueError('Native asset install name differs from Flutter manifest: ' + name)


def validate_manifest(manifest, target, frameworks, *, hooks=None):
    """Check IDs, target paths, binary slices and completeness before bundling."""
    version = manifest.get('format-version')
    assets = manifest.get('native-assets')
    if (set(manifest) != {'format-version', 'native-assets'} or version != [1, 0, 0]
            or any(type(n) is not int for n in version) or not isinstance(assets, dict)):
        raise ValueError('Not a Flutter native assets 1.0.0 manifest')
    if assets and set(assets) != target_keys(target):
        raise ValueError('Native asset architecture mismatch')
    if any(not isinstance(values, dict) or not values for values in assets.values()):
        raise ValueError('Invalid target asset map')
    if any(values != next(iter(assets.values())) for values in assets.values()):
        raise ValueError('Native asset identity differs between slices')
    if hooks is not None:
        linked_ids = {}
        modes = {'dynamic_loading_bundle': 'absolute', 'dynamic_loading_system': 'system',
                 'dynamic_loading_process': 'process', 'dynamic_loading_executable': 'executable'}
        for entry in hooks['code_assets']:
            key = entry['os'] + '_' + entry['arch']
            item = entry['asset']
            enc = item['encoding']
            ident = enc['id']
            link = enc['link_mode']
            loc = assets.get(key, {}).get(ident)
            if (item['type'] != 'code_assets/code' or ident in linked_ids.setdefault(key, set())
                    or not isinstance(loc, list) or not loc or loc[0] != modes.get(link['type'])
                    or (loc[0] == 'system' and loc != ['system', link['uri']])):
                raise ValueError('Flutter hook and manifest disagree: ' + str(ident))
            linked_ids[key].add(ident)
        if linked_ids != {key: set(values) for key, values in assets.items()}:
            raise ValueError('SDK hook ID/architecture coverage mismatch')
    names = set()
    for ident, loc in next(iter(assets.values()), {}).items():
        if (not re.fullmatch(r'package:[A-Za-z0-9_]+/[^\x00-\x1f]+', ident)
                or not isinstance(loc, list) or not loc or any(type(s) is not str for s in loc)):
            raise ValueError('Invalid native asset entry: ' + ident)
        if loc in (['process'], ['executable']):
            continue
        if len(loc) == 2 and loc[0] == 'system' and loc[1].startswith(('/usr/lib/', '/System/Library/')):
            if '..' in loc[1].split('/') or '\\' in loc[1] or '\0' in loc[1]:
                raise ValueError('Invalid Apple system asset')
            continue
        match = BUNDLE_NAME.fullmatch(loc[1]) if len(loc) == 2 and loc[0] == 'absolute' else None
        if not match or match[1].casefold() in {'.', '..', 'app', 'flutter', 'fluttermacos'}:
            raise ValueError('Invalid Apple framework path for ' + ident)
        name = match[1]
        if name.casefold() in {s.casefold() for s in names}:
            raise ValueError('Duplicate Apple framework: ' + name)
        names.add(name)
        folder = frameworks / (name + '.framework')
        binary = folder / name
        if (linked(frameworks) or linked(folder) or linked(binary) or not binary.is_file()
                or linked(folder / 'Info.plist') or not (folder / 'Info.plist').is_file()):
            raise ValueError('Missing or linked framework: ' + name)
        verify_framework(folder, name, target, loc[1])
    if linked(frameworks) or (frameworks.exists() and not frameworks.is_dir()):
        raise ValueError('Invalid frameworks directory')
    actual = {p.name for p in frameworks.iterdir()} if frameworks.is_dir() else set()
    if actual != {n + '.framework' for n in names}:
        raise ValueError('Unlisted or missing Apple native frameworks')
    return names


def verify_sdk_output(directory, meta):
    mode = meta.get('nativeAssetsMode')
    if mode not in ('wsl', 'sdk'):
        raise ValueError('Regenerate the release kernel with Manager 4.02')
    if meta.get('sdkNativeAssetYaml') or (directory / 'native_asset.yaml').exists() or linked(directory / 'native_asset.yaml'):
        raise ValueError('Legacy YAML is incompatible with the Flutter 3.50 Apple release target')
    records = (('sdkRecordedUses', USAGE_FILE, 'Flutter KernelSnapshot', True),
               ('sdkHookResult', HOOK_FILE, 'Flutter LinkHooks', mode == 'sdk'),
               ('sdkNativeAssetsJson', MANIFEST_FILE, 'Flutter InstallCodeAssets', mode == 'sdk'))
    verified = {}
    for key, name, producer, required in records:
        receipt = meta.get(key)
        if receipt is None:
            if required or (directory / name).exists() or linked(directory / name):
                raise ValueError('Missing or unrecorded SDK output: ' + name)
            continue
        if (receipt != file_receipt(directory, name, producer)
                or meta['files'].get(name) != receipt['sha256']):
            raise ValueError('SDK output digest mismatch: ' + name)
        verified[key] = receipt['sha256']
    hooks = None
    if 'sdkHookResult' in verified:
        hooks = read_json(directory / HOOK_FILE)
        if not all(isinstance(hooks.get(k), list) for k in ('code_assets', 'data_assets', 'dependencies')):
            raise ValueError('Invalid combined Flutter hook result')
    bundle = directory / ASSET_FILE
    frameworks = directory / 'sdk-frameworks'
    if mode == 'sdk':
        if (linked(bundle) or not bundle.is_file() or sha(bundle) != verified['sdkNativeAssetsJson']
                or meta['files'].get(ASSET_FILE) != verified['sdkNativeAssetsJson']):
            raise ValueError('Flutter native_assets.json was not bundled unchanged')
        manifest = read_json(directory / MANIFEST_FILE)
        validate_manifest(manifest, meta['target'], frameworks, hooks=hooks)
        represented = {ident.split('/', 1)[0].removeprefix('package:')
                       for values in manifest['native-assets'].values() for ident in values}
        if represented != set(meta['pendingNativeCodeHooks']):
            raise ValueError('SDK hook packages do not match the release kernel')
    elif ('sdkNativeAssetsJson' in verified or bundle.exists() or linked(bundle)
          or frameworks.exists() or linked(frameworks)):
        raise ValueError('Ambiguous SDK and WSL native asset outputs')
    return verified


def stage_prebuilt_runtime(work, meta):
    """Reuse InstallCodeAssets, or stage an explicitly empty cross runtime."""
    kernel = work / 'flutter_kernel'
    verify_sdk_output(kernel, meta)
    installed = meta['nativeAssetsMode'] == 'sdk'
    if not installed and meta['pendingNativeCodeHooks']:
        raise ValueError('Cannot skip the declared WSL hooks')
    out = work / 'native-runtime'
    if linked(out):
        raise ValueError('Linked native runtime')
    with tempfile.TemporaryDirectory(dir=work) as temp:
        temp = Path(temp)
        stage = temp / 'stage'
        stage.mkdir()
        src = kernel / 'sdk-frameworks'
        if src.is_dir():
            shutil.copytree(src, stage / 'Frameworks')
        else:
            (stage / 'Frameworks').mkdir()
        if installed:
            shutil.copy2(kernel / MANIFEST_FILE, stage / BUNDLE_FILE)
        else:
            (stage / BUNDLE_FILE).write_text(json.dumps({
                'format-version': [1, 0, 0], 'native-assets': {},
            }), encoding='utf8')
        files = {p.relative_to(stage).as_posix(): sha(p) for p in stage.rglob('*') if p.is_file()}
        expected = {'Frameworks/' + k.removeprefix('sdk-frameworks/'): v
                    for k, v in meta['files'].items() if k.startswith('sdk-frameworks/')}
        expected[BUNDLE_FILE] = meta['files'][MANIFEST_FILE] if installed else sha(stage / BUNDLE_FILE)
        if files != expected:
            raise ValueError('SDK runtime changed while staging')
        (stage / 'runtime.json').write_text(json.dumps({
            'status': 'RUNTIME_PAYLOAD_STAGED', 'target': meta['target'],
            'files': files, 'signed': False, 'source': 'Flutter InstallCodeAssets' if installed else 'No WSL hooks',
        }, indent=2), encoding='utf8')
        previous = temp / 'previous'
        if out.exists():
            out.rename(previous)
        try:
            stage.rename(out)
        except OSError:
            if previous.exists():
                previous.rename(out)
            raise
    return out / 'runtime.json'


def runtime_inventory(root, target, data):
    work = root / target
    base = work / 'native-runtime'
    path = base / 'runtime.json'
    if (data['runtime'] != target + '/native-runtime/runtime.json' or linked(base)
            or linked(path) or sha(path) != data['runtimeSHA256']):
        raise ValueError('Native runtime receipt mismatch')
    runtime = read_json(path)
    actual = {}
    for item in base.rglob('*'):
        if linked(item):
            raise ValueError('Linked native runtime payload')
        if item != path and item.is_file():
            actual[item.relative_to(base).as_posix()] = sha(item)
    if (runtime.get('target') != target or runtime.get('status') != 'RUNTIME_PAYLOAD_STAGED'
            or actual != runtime.get('files') or BUNDLE_FILE not in actual):
        raise ValueError('Native runtime inventory mismatch')
    return base


def expected_manifest(root, target, data, meta):
    """Compute the exact target map, never treating an empty hook set as an error."""
    work = root / target
    if data['nativeAssetsMode'] != meta['nativeAssetsMode']:
        raise ValueError('Native asset source changed')
    declared = meta['pendingNativeCodeHooks']
    if data['runtime'] is None:
        raise ValueError('Missing native runtime')
    runtime = runtime_inventory(root, target, data)
    expected = read_json(runtime / BUNDLE_FILE)
    if data['nativeAssetsMode'] == 'sdk':
        if sha(runtime / BUNDLE_FILE) != meta['files'][MANIFEST_FILE]:
            raise ValueError('Runtime is not the original SDK manifest')
        expected_files = {'Frameworks/' + k.removeprefix('sdk-frameworks/'): v
                          for k, v in meta['files'].items() if k.startswith('sdk-frameworks/')}
        expected_files[BUNDLE_FILE] = meta['files'][MANIFEST_FILE]
        if read_json(runtime / 'runtime.json')['files'] != expected_files:
            raise ValueError('Installed SDK binaries changed')
    else:
        for mapping in expected['native-assets'].values():
            for ident, loc in mapping.items():
                if not isinstance(loc, list) or len(loc) != 2 or loc[0] != 'absolute':
                    raise ValueError('Unsupported WSL asset path: ' + ident)
                loc[1] = '@rpath/' + loc[1]
    hooks = read_json(work / 'flutter_kernel' / HOOK_FILE) if meta.get('sdkHookResult') else None
    validate_manifest(expected, target, work / 'native-runtime/Frameworks', hooks=hooks)
    represented = {ident.split('/', 1)[0].removeprefix('package:')
                   for values in expected['native-assets'].values() for ident in values}
    if represented != set(declared):
        raise ValueError('Native runtime package coverage mismatch')
    return expected

