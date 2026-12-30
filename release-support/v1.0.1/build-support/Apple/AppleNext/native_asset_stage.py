"""Stage verified dynamic code assets; do not claim runtime packaging is complete."""
import hashlib
import json
from pathlib import Path
import shutil
from native_asset_verify import verify_macho


def stage(root, receipt):
    root = Path(root).resolve()
    receipt = Path(receipt)
    data = json.loads(receipt.read_text())
    target, arch = data['target'], data['arch']
    if target not in ('ios', 'macos') or arch not in ('arm64', 'x86_64') or (target == 'ios' and arch != 'arm64'):
        raise ValueError('Invalid target')
    out = receipt.parent / 'staged-assets'
    out.mkdir(exist_ok=True)
    index = out / 'asset-index.json'
    index.unlink(missing_ok=True)
    assets = {}
    names = {}
    for package, record in sorted(data['packages'].items()):
        raw_output = (root / record['output']).resolve(strict=True)
        if not raw_output.is_relative_to(receipt.parent.resolve()) or hashlib.sha256(raw_output.read_bytes()).hexdigest() != record['sha256']:
            raise ValueError('Hook output path/hash mismatch')
        if json.loads(raw_output.read_text()) .get('assets', []) != record['assets']:
            raise ValueError('Hook output asset list mismatch')
        verified = {a['id']: a for a in record['verified_dylibs']}
        if len(verified) != len(record['verified_dylibs']):
            raise ValueError('Duplicate verified asset ID')
        for raw in record['assets']:
            if raw.get('type') != 'code_assets/code':
                raise ValueError('Unsupported asset type')
            value = raw.get('encoding', raw)
            ident = value.get('id')
            if not isinstance(ident, str) or not ident or ident in assets or ident not in verified:
                raise ValueError('Missing, duplicate or unverified code asset: ' + str(ident))
            item = verified[ident]
            src = (root / item['path']).resolve(strict=True)
            if not src.is_relative_to(root) or hashlib.sha256(src.read_bytes()).hexdigest() != item['sha256']:
                raise ValueError('Asset path/hash mismatch')
            verify_macho(src, target, arch)
            name = src.name
            if name in names and names[name] != item['sha256']:
                raise ValueError('Conflicting library basename: ' + name)
            names[name] = item['sha256']
            dest = out / name
            shutil.copyfile(src, dest)
            assets[ident] = {'package': package, 'file': name, 'sha256': item['sha256'], 'runtime_candidate': '@rpath/' + name}
    if not assets:
        raise ValueError('No verified code assets')
    index.write_text(json.dumps({'status':'ASSETS_STAGED_NOT_PACKAGED','target':target,'arch':arch,'assets':assets}, indent=2)+'\n')
    return index
