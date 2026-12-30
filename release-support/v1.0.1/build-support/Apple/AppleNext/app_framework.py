"""Assemble verified Dart AOT and Flutter assets; no signing or Runner link."""
import json, plistlib, shutil, subprocess, sys, tempfile
from pathlib import Path
from engine import sha, verify_macho, REV
from apple_assets import MANIFEST_FILE, ASSET_FILE, verify_sdk_output

def build(root,target):
    work=root/target; kernel=work/'flutter_kernel'; meta=json.loads((kernel/'kernel.json').read_text())
    if meta['target']!=target or meta['engineRevision']!=REV: raise ValueError('Kernel identity mismatch')
    assets=kernel/'flutter_assets'
    actual={p.relative_to(kernel).as_posix():sha(p) for p in assets.rglob('*') if p.is_file()}
    expected={k:v for k,v in meta['files'].items() if k.startswith('flutter_assets/')}
    if not actual or actual!=expected or sha(kernel/'app.dill')!=meta['files']['app.dill']: raise ValueError('Kernel/assets integrity mismatch')
    from native_asset_pre_aot import checked
    native = checked(root,target)
    sdk_outputs = verify_sdk_output(kernel, meta)
    archs=['arm64'] if target=='ios' else ['arm64','x86_64']; binaries=[]
    for arch in archs:
        folder=work/'aot'/arch; info=json.loads((folder/'aot.json').read_text()); binary=folder/'App.framework/App'
        if (info['target'],info['architecture'],info['engine'],info['kernelSHA256'],info['sha256'])!=(target,arch,REV,meta['files']['app.dill'],sha(binary)): raise ValueError('AOT receipt mismatch')
        if info.get('nativePreAotSHA256') != sha(work/'native-pre-aot.json'): raise ValueError('AOT native asset receipt mismatch')
        if (info.get('nativeManifestSHA256') != native['officialManifestSHA256']
                or info.get('nativeManifestFile') != MANIFEST_FILE
                or info.get('nativeAssetsMode') != native['nativeAssetsMode']
                or info.get('nativeManifestOfficial') is not True
                or info.get('sdkInputsVerified') != sdk_outputs):
            raise ValueError('AOT native manifest identity mismatch')
        verify_macho(binary.read_bytes(),target,[arch]); binaries.append(binary)
    out=work/'app-framework'; out.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out) as tmp:
        fw=Path(tmp)/'App.framework'; fw.mkdir(); binary=fw/'App'
        if len(binaries)==1: shutil.copy2(binaries[0],binary)
        else: subprocess.run(['llvm-lipo','-create',*map(str,binaries),'-output',str(binary)],check=True)
        versions=verify_macho(binary.read_bytes(),target,archs); binary.chmod(0o755)
        resources=fw if target=='ios' else fw/'Resources'; resources.mkdir(exist_ok=True)
        shutil.copytree(assets,resources/'flutter_assets')
        manifest = resources / ASSET_FILE
        if native['nativeAssetsMode'] == 'wsl':
            if manifest.exists() or manifest.is_symlink():
                raise ValueError('Unexpected manifest in cross-build Flutter assets')
            shutil.copy2(work / MANIFEST_FILE, manifest)
        if (sha(manifest) != native['officialManifestSHA256']
                or checked(root, target) != native):
            raise ValueError('Bundled native asset manifest changed')
        info={'CFBundleIdentifier':'io.flutter.flutter.app','CFBundleName':'App','CFBundleExecutable':'App','CFBundlePackageType':'FMWK','CFBundleVersion':'1','CFBundleShortVersionString':'1.0','CFBundleInfoDictionaryVersion':'6.0',('MinimumOSVersion' if target=='ios' else 'LSMinimumSystemVersion'):max(versions.values(),key=lambda s:tuple(map(int,s.split('.'))))}
        (resources/'Info.plist').write_bytes(plistlib.dumps(info))
        dest=out/fw.name; previous=Path(tmp)/'previous'
        if dest.exists(): dest.rename(previous)
        try: fw.rename(dest)
        except OSError:
            if previous.exists(): previous.rename(dest)
            raise
        (out/'framework.json').write_text(json.dumps({'status':'FRAMEWORK_STAGED','target':target,'nativeManifestSHA256':native['officialManifestSHA256'],'architectures':versions,'files':{p.relative_to(dest).as_posix():sha(p) for p in dest.rglob('*') if p.is_file()},'signed':False,'appLinked':False},indent=2))
if __name__=='__main__': build(Path(sys.argv[1]).resolve(),sys.argv[2])
