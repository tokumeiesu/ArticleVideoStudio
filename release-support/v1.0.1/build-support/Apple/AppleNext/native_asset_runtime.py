"""Prepare Flutter native asset manifest and unsigned framework payload."""
import hashlib, json, plistlib, shutil, subprocess, tempfile
from native_asset_paths import load_paths, rewrite_dependencies
from pathlib import Path
from native_asset_verify import verify_macho


def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def build(root, target, indexes):
    archs = ['arm64'] if target == 'ios' else ['arm64', 'x86_64']
    records = {}
    for index in indexes:
        data = json.loads(index.read_text())
        arch = data['arch']
        if data['target'] != target or arch not in archs or arch in records:
            raise ValueError('Invalid native asset index target')
        records[arch] = (index.parent, data['assets'])
    if set(records) != set(archs): raise ValueError('Missing native asset architecture')
    first = records[archs[0]][1]
    if any(set(v[1]) != set(first) for v in records.values()): raise ValueError('Asset IDs differ across architectures')
    tool = shutil.which('llvm-install-name-tool') or shutil.which('install_name_tool')
    if not tool: raise ValueError('llvm-install-name-tool is required')
    work = root / target / 'native-runtime'; work.mkdir(exist_ok=True)
    receipt = work / 'runtime.json'; receipt.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(dir=work) as tmp:
        tmp = Path(tmp); frameworks = tmp / 'Frameworks'; frameworks.mkdir()
        mapping = {}; names = set(); aliases = {a: {} for a in archs}
        for ident in sorted(first):
            name = "NativeAsset_" + hashlib.sha256(ident.encode()).hexdigest()[:24]
            for arch in archs:
                folder, assets = records[arch]; record = assets[ident]
                src = (folder / record["file"]).resolve(strict=True)
                if not src.is_relative_to(folder.resolve()) or digest(src) != record["sha256"]: raise ValueError("Native asset hash/path mismatch")
                verify_macho(src, target, arch)
                old, _ = load_paths(src)
                new = "@rpath/" + name + ".framework/" + name
                for key in (old, str(src)):
                    if key in aliases[arch] and aliases[arch][key] != new: raise ValueError("Ambiguous native dependency: " + key)
                    aliases[arch][key] = new
        for ident, item in sorted(first.items()):
            name = 'NativeAsset_' + hashlib.sha256(ident.encode()).hexdigest()[:24]
            if name in names: raise ValueError('Framework name collision')
            names.add(name)
            relative = name + '.framework/' + name
            mapping[ident] = ['absolute', relative]
            fw = frameworks / (name + '.framework'); fw.mkdir()
            slices = []
            for arch in archs:
                folder, assets = records[arch]; record = assets[ident]
                src = (folder / record['file']).resolve(strict=True)
                if not src.is_relative_to(folder.resolve()) or digest(src) != record['sha256']: raise ValueError('Native asset hash/path mismatch')
                verify_macho(src, target, arch)
                dest = tmp / (name + '-' + arch); shutil.copy2(src, dest)
                subprocess.run([tool, '-id', '@rpath/' + relative, str(dest)], check=True)
                rewrite_dependencies(dest, aliases[arch], tool)
                verify_macho(dest, target, arch); slices.append(dest)
            binary = fw / name
            if len(slices) == 1: shutil.copy2(slices[0], binary)
            else: subprocess.run(['llvm-lipo', '-create', *map(str,slices), '-output', str(binary)], check=True)
            binary.chmod(0o755)
            (fw / 'Info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier':'org.avs.native.'+name.lower().replace('_','-'),'CFBundleExecutable':name,'CFBundleName':name,'CFBundlePackageType':'FMWK','CFBundleVersion':'1','CFBundleShortVersionString':'1.0'}))
        manifest = {'format-version':[1,0,0], 'native-assets':{target+'_'+('x64' if a=='x86_64' else a):mapping for a in archs}}
        (tmp/'NativeAssetsManifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
        for name in ('Frameworks','NativeAssetsManifest.json'):
            dest=work/name
            if dest.is_dir(): shutil.rmtree(dest)
            elif dest.exists(): dest.unlink()
            (tmp/name).rename(dest)
    receipt.write_text(json.dumps({'status':'RUNTIME_PAYLOAD_STAGED','target':target,'signed':False,'files':{p.relative_to(work).as_posix():digest(p) for p in work.rglob('*') if p.is_file()}},indent=2))
    return receipt
