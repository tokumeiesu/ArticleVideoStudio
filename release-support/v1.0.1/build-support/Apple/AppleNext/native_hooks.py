"""Run staged Dart build hooks with explicit target input; retain raw protocol output."""
import hashlib
from urllib.parse import urlparse, unquote
from native_asset_verify import verify_macho
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def hook_environment(tools, target, sdk, clang, linker, ar):
    """Limit SDK queries and linker forwarding to the lifetime of one WSL hook."""
    if target not in ('ios', 'macos'):
        raise ValueError('Unsupported Apple SDK target')
    scripts = {
        'xcrun': r"""#!/bin/sh
case "$*" in
  --version) echo "AVS SDK resolver 4.2.0" ;;
  "--sdk $AVS_HOOK_SDK --show-sdk-path"|"--show-sdk-path --sdk $AVS_HOOK_SDK")
    printf '%s\n' "$SDKROOT" ;;
  *) echo "Requested Apple SDK or command cannot be located" >&2; exit 1 ;;
esac
""",
        'clang': r"""#!/bin/sh
for arg do
  case "$arg" in
    -c|-S|-E|--version|-dumpversion|-print-resource-dir)
      exec "$AVS_HOOK_CLANG" "$@" ;;
  esac
done
exec "$AVS_HOOK_CLANG" -fuse-ld=lld "--ld-path=$AVS_HOOK_LD" -Wl,-headerpad_max_install_names "$@"
""",
    }
    for name, script in scripts.items():
        path = tools / name
        path.write_text(script, encoding='utf8')
        path.chmod(0o700)
    return dict(os.environ, SDKROOT=str(sdk), CC=str(tools / 'clang'), CXX=str(tools / 'clang'),
                AR=str(ar), AVS_HOOK_CLANG=str(clang), AVS_HOOK_LD=str(linker),
                AVS_HOOK_SDK='iphoneos' if target == 'ios' else 'macosx',
                PATH=str(tools) + os.pathsep + os.environ['PATH'])


def run_hooks(root, target, arch, dart, sdk, clang, linker, ar):
    staged = root / target / 'pub-native'
    config = staged / 'hook-packages' / 'package_config.json'
    out = root / target / 'native-hooks' / arch
    out.mkdir(parents=True, exist_ok=True)
    receipt = out / 'receipt.json'
    receipt.unlink(missing_ok=True)
    records = {}
    for marker in sorted(staged.glob('*.native-hook')):
        name = marker.stem
        package = staged / 'hook-packages' / name
        hook = package / 'hook/build.dart'
        if not hook.is_file():
            raise ValueError('Missing hook: ' + name)
        folder = out / name
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir()
        shared = folder / 'shared'; shared.mkdir()
        output = folder / 'output.json'
        code = {'target_os': target, 'target_architecture': 'x64' if arch == 'x86_64' else arch,
                'link_mode_preference': 'dynamic',
                'c_compiler': {'cc': str(clang), 'ld': str(linker), 'ar': str(ar)}}
        code[target] = {'target_version': 16 if target == 'ios' else 12}
        if target == 'ios': code[target]['target_sdk'] = 'iphoneos'
        # hooks 2.x uses native filesystem paths, not file: URIs, and
        # computes the per-configuration output directory under out_dir_shared.
        data = {'package_name': name, 'package_root': str(package) + '/',
                'out_file': str(output), 'out_dir_shared': str(shared) + '/',
                'config': {'build_asset_types': ['code_assets/code'], 'linking_enabled': False,
                           'extensions': {'code_assets': code}}}
        with tempfile.TemporaryDirectory(prefix='avs-hook-tools-') as tools:
            env = hook_environment(Path(tools), target, sdk, clang, linker, ar)
            code['c_compiler']['cc'] = env['CC']
            inp = folder / 'input.json'
            inp.write_text(json.dumps(data, indent=2), encoding='utf8')
            with (folder / 'hook.log').open('wb') as log:
                subprocess.run([str(dart), '--packages='+str(config), str(hook), '--config='+str(inp)],
                               cwd=package, env=env, stdout=log, stderr=subprocess.STDOUT, check=True)
        result = json.loads(output.read_text())
        if result.get('assets_for_linking'):
            raise ValueError('Link hooks require the Flutter SDK route: ' + name)
        verified = []
        for asset in result.get('assets', []):
            if asset.get('type') != 'code_assets/code':
                continue
            value = asset.get('encoding', asset)
            file = value.get('file')
            if not file:
                continue
            uri = urlparse(file)
            if uri.scheme not in ('', 'file') or uri.netloc not in ('', 'localhost'):
                raise ValueError('Unsupported native asset URI: ' + file)
            path = Path(unquote(uri.path) if uri.scheme else file)
            if not path.is_absolute(): path = folder / path
            path = path.resolve(strict=True)
            if not path.is_relative_to(folder.resolve()):
                raise ValueError('Native asset outside hook output directory: ' + str(path))
            verified.append({'id': value.get('id'), 'path': str(path.relative_to(root)), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest(), **verify_macho(path, target, arch)})
        records[name] = {'output': str(output.relative_to(root)), 'sha256': hashlib.sha256(output.read_bytes()).hexdigest(), 'assets': result.get('assets', []), 'verified_dylibs': verified}
    receipt.write_text(json.dumps({'status':'HOOK_OUTPUT_UNVERIFIED','target':target,'arch':arch,'packages':records}, indent=2))
    return receipt

if __name__ == '__main__':
    run_hooks(Path(sys.argv[1]).resolve(), *sys.argv[2:])
