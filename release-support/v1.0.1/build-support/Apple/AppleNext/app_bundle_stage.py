"""Stage verified unsigned Apple bundle components; never claim a runnable app."""
import hashlib, json, shutil, tempfile, plistlib, zipfile, stat, os
import engine
import subprocess
from pathlib import Path

def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def checked_tree(folder, files):
    actual = {p.relative_to(folder).as_posix(): digest(p) for p in folder.rglob('*') if p.is_file()}
    if actual != files or not actual:
        raise ValueError('Bundle component inventory mismatch: '+str(folder))

def stage_engine(work, target, frameworks):
    name = engine.SOURCES[target][-1]
    folder = work / 'engine'
    meta = json.loads((folder / 'engine.json').read_text())
    archive = folder / meta['package']
    if meta['target'] != target or meta['revision'] != engine.REV or digest(archive) != meta['sha256']:
        raise ValueError('Engine receipt mismatch')
    prefix = name + '.framework'
    links = []
    with zipfile.ZipFile(archive) as z:
        seen = set()
        for item in z.infolist():
            rel = Path(item.filename)
            if rel.is_absolute() or '..' in rel.parts or not rel.parts or rel.parts[0] != prefix or '\\' in item.filename or rel in seen:
                raise ValueError('Unsafe engine archive member')
            seen.add(rel)
            dest = frameworks / rel
            mode = item.external_attr >> 16
            if stat.S_ISLNK(mode):
                value = z.read(item).decode('utf-8')
                if Path(value).is_absolute(): raise ValueError('Absolute engine symlink')
                links.append((dest, value))
            elif item.is_dir(): dest.mkdir(parents=True, exist_ok=True)
            else:
                dest.parent.mkdir(parents=True, exist_ok=True)
                with z.open(item) as src, dest.open('xb') as dst: shutil.copyfileobj(src, dst)
                dest.chmod(mode & 0o777 or 0o644)
        for dest, value in links:
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.symlink_to(value)
        for dest, _ in links:
            if not dest.resolve(strict=True).is_relative_to((frameworks / prefix).resolve()):
                raise ValueError('Engine symlink escapes framework')
    binary = frameworks / prefix / ('Versions/A' if target == 'macos' else '') / name
    engine.verify_macho(binary.read_bytes(), target, ['arm64','x86_64'] if target == 'macos' else ['arm64'])
    binary.chmod(0o755)
    return prefix

def stage(root, target, runtime_receipt, runners=None):
    if target not in ('ios', 'macos'): raise ValueError('Unsupported target')
    work = root / target
    from native_asset_pre_aot import checked
    from apple_assets import ASSET_FILE, MANIFEST_FILE, read_json
    native = checked(root, target)
    if not native['runtime'] or runtime_receipt != root / native['runtime']:
        raise ValueError('Unexpected runtime component source')
    runtime = runtime_receipt.parent
    meta = json.loads(runtime_receipt.read_text())
    if meta['target'] != target or meta['status'] != 'RUNTIME_PAYLOAD_STAGED': raise ValueError('Runtime receipt mismatch')
    for name, expected in meta['files'].items():
        path = (runtime / name).resolve(strict=True)
        if not path.is_relative_to(runtime.resolve()) or digest(path) != expected: raise ValueError('Runtime file mismatch')
    native_files = {k.removeprefix('Frameworks/'): v for k, v in meta['files'].items()
                    if k.startswith('Frameworks/')}
    if native_files:
        checked_tree(runtime / 'Frameworks', native_files)
    elif any((runtime / 'Frameworks').iterdir()):
        raise ValueError('Unrecorded native framework')
    app = work / 'app-framework' / 'App.framework'
    fw = json.loads((app.parent / 'framework.json').read_text())
    if fw['target'] != target or fw['status'] != 'FRAMEWORK_STAGED': raise ValueError('AOT receipt mismatch')
    checked_tree(app, fw['files'])
    out = work / 'bundle-components'; out.mkdir(exist_ok=True)
    receipt = out / 'bundle.json'; receipt.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(dir=out) as tmp:
        dest = Path(tmp) / 'AVS.app'
        frameworks = dest / ('Frameworks' if target == 'ios' else 'Contents/Frameworks')
        frameworks.mkdir(parents=True)
        shutil.copytree(app, frameworks / 'App.framework')
        engine_name = stage_engine(work, target, frameworks)
        for component in sorted((runtime / 'Frameworks').iterdir()):
            if not component.is_dir() or component.suffix != '.framework': raise ValueError('Unexpected runtime component')
            shutil.copytree(component, frameworks / component.name)
        runner_staged = False
        if runners is not None:
            from runner_link import verify_executable
            arches = ['arm64'] if target == 'ios' else ['arm64', 'x86_64']
            if set(runners) != set(arches): raise ValueError('Runner architecture inventory mismatch')
            binaries = []
            for arch in arches:
                entry = runners[arch]
                binary = (root / entry['path']).resolve(strict=True)
                if not binary.is_relative_to((work / 'runner-link').resolve()) or digest(binary) != entry['sha256']:
                    raise ValueError('Runner receipt mismatch')
                verify_executable(binary, target, arch)
                binaries.append(binary)
            executable = dest / ('Runner' if target == 'ios' else 'Contents/MacOS/Runner')
            executable.parent.mkdir(parents=True, exist_ok=True)
            if target == 'ios': shutil.copy2(binaries[0], executable)
            else:
                lipo = shutil.which('llvm-lipo') or shutil.which('lipo')
                if not lipo: raise ValueError('llvm-lipo required for universal Runner')
                subprocess.run([lipo, '-create', *map(str,binaries), '-output', str(executable)], check=True)
                for arch in arches:
                    thin = Path(tmp) / ('Runner-' + arch)
                    subprocess.run([lipo, str(executable), '-thin', arch, '-output', str(thin)], check=True)
                    verify_executable(thin, target, arch)
                    if digest(thin) != runners[arch]['sha256']: raise ValueError('Universal Runner slice mismatch')
            executable.chmod(0o755)
            runner_staged = True
        from bundle_metadata import stage as stage_metadata
        entitlements = stage_metadata(work / "app", target, dest, out)
        resources = frameworks / 'App.framework'
        if target == 'macos':
            resources /= 'Resources'
        manifest = resources / ASSET_FILE
        if (fw.get('nativeManifestSHA256') != native['officialManifestSHA256']
                or digest(manifest) != native['officialManifestSHA256']
                or read_json(manifest) != read_json(work / MANIFEST_FILE)
                or checked(root, target) != native):
            raise ValueError('Final native asset manifest mismatch')
        for name, expected in native_files.items():
            if digest(frameworks / name) != expected:
                raise ValueError('Final Apple code asset mismatch: ' + name)
        files = {p.relative_to(dest).as_posix():digest(p) for p in dest.rglob('*') if p.is_file()}
        final = out / 'AVS.app.partial'
        if final.exists(): shutil.rmtree(final)
        dest.rename(final)
        checked_tree(final, files)
        receipt.write_text(json.dumps({'status':'BUNDLE_COMPONENTS_STAGED','target':target,'nativeManifestSHA256':native['officialManifestSHA256'],'signed':False,'appLinked':False,'runnerStaged':runner_staged,'entitlementsSHA256':digest(entitlements) if entitlements else None,'engineFramework':engine_name,'symlinks':{p.relative_to(final).as_posix():os.readlink(p) for p in final.rglob('*') if p.is_symlink()},'files':files},indent=2))
    return receipt
