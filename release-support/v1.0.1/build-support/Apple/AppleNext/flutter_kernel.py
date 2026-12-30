"""Build Apple release kernels and Metal Flutter assets in staged AVS Next copies.

Run python -B AppleNext/flutter_kernel.py <release-root> [--target ios|macos].
Uses the Manager's existing Windows Flutter SDK. Does not produce or sign apps.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from apple_assets import MANIFEST_FILE, USAGE_FILE, file_receipt, verify_sdk_output
from urllib.parse import urljoin, urlsplit
from urllib.request import url2pathname


HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[3] / "UniversalManager/Toolchains/Next"
FLUTTER = TOOLS / "flutter"
CACHE = FLUTTER / "bin/cache"
PACKAGE_CONFIG = FLUTTER / "packages/flutter_tools/.dart_tool/package_config.json"
DART = [CACHE / "dart-sdk/bin/dart.exe", f"--packages={PACKAGE_CONFIG}"]
PUB = [*DART, CACHE / "flutter_tools.snapshot", "--no-version-check", "pub", "get"]


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read(path):
    return json.loads(path.read_text(encoding="utf8"))


def inventory(directory):
    files = {}
    for path in sorted(directory.rglob("*")):
        if path.is_symlink() or (hasattr(path, "is_junction") and path.is_junction()):
            raise RuntimeError(f"Unexpected link in kernel output: {path}")
        name = path.relative_to(directory).as_posix()
        if path.is_file() and name != "kernel.json":
            files[name] = sha256(path)
    return files


def check_previous(dest, target):
    if dest.is_symlink() or (hasattr(dest, "is_junction") and dest.is_junction()):
        raise RuntimeError(f"Unexpected linked kernel directory: {dest}")
    if not dest.exists():
        return
    metadata = dest / "kernel.json"
    if (dest.resolve() != dest or not metadata.is_file() or metadata.is_symlink()
            or (hasattr(metadata, "is_junction") and metadata.is_junction())):
        raise RuntimeError(f"Unexpected existing output: {dest}")
    old = read(dest / "kernel.json")
    if (old.get("status") != "release-kernel-and-assets" or old.get("target") != target
            or inventory(dest) != old.get("files")):
        raise RuntimeError(f"Preserving modified kernel output: {dest}")


def publish_kernel(result, dest, previous, target):
    """Validate the complete staged output before replacing the previous kernel."""
    check_previous(result, target)
    check_previous(dest, target)
    if previous.exists() or previous.is_symlink():
        raise RuntimeError("Unexpected kernel backup path")
    if dest.exists():
        dest.rename(previous)
    try:
        result.rename(dest)
    except OSError:
        if previous.exists():
            previous.rename(dest)
        raise


def native_hooks(app):
    # These dependencies supply native code only. New hooks may also produce
    # data assets, so review them before building a partial asset directory.
    config = app / ".dart_tool/package_config.json"
    hooks = []
    for package in read(config)["packages"]:
        uri = urlsplit(urljoin(config.as_uri(), package["rootUri"]))
        if uri.scheme != "file":
            raise RuntimeError(f"Unsupported dependency URI for {package['name']}")
        folder = Path(url2pathname(uri.path))
        for hook in ("build", "link"):
            source = folder / "hook" / f"{hook}.dart"
            if not source.is_file():
                continue
            if hook != "build" or package["name"] not in {"objective_c", "flutter_soloud"}:
                raise RuntimeError(f"Unreviewed asset hook: {source}")
            hooks.append(package["name"])
    return sorted(hooks)


def verify(app, result):
    with (result / "app.dill").open("rb") as stream:
        header = stream.read(18)
    revision = (CACHE / "dart-sdk/revision").read_bytes().strip()
    if header[:4] != b"\x90\xab\xcd\xef" or header[8:18] != revision[:10]:
        raise RuntimeError("Invalid kernel or unexpected Dart SDK revision")
    assets = result / "flutter_assets"
    for name in ("AssetManifest.bin", "FontManifest.json", "NOTICES.Z"):
        if not (assets / name).stat().st_size:
            raise RuntimeError(f"Missing Flutter asset: {name}")
    shaders = {s.name: s for s in (assets / "shaders").glob("*.frag")}
    expected = {s.name for s in (app / "shaders").glob("*.frag")}
    if not expected or not expected.issubset(shaders):
        raise RuntimeError(f"Missing AVS shaders: {sorted(expected - shaders.keys())}")
    for name, path in shaders.items():
        shader = path.read_bytes()
        if shader[4:8] != b"IPLR" or b"metal_stdlib" not in shader:
            raise RuntimeError(f"Not a Metal runtime shader: {name}")
    return sorted(shaders)


def verify_sdk_hook_result(result, enabled):
    path = result / "link_hooks_result.json"
    if not enabled:
        if path.exists() or path.is_symlink():
            raise RuntimeError("Unexpected SDK hook result in legacy mode")
        return None
    if not path.is_file() or path.is_symlink():
        raise RuntimeError("Flutter SDK hook result missing")
    data = read(path)
    if not isinstance(data, dict) or not data:
        raise RuntimeError("Invalid Flutter SDK hook result object")
    return {"path": path.name, "sha256": sha256(path), "producer": "Flutter LinkHooks"}


def sdk_hook_mode(env):
    """Reject inconsistent SDK mode before pub, hooks or kernel compilation."""
    values = [env.get(key, "0") for key in
              ("AVS_FLUTTER_SDK_HOOKS", "AVS_FLUTTER_INSTALL_CODE_ASSETS")]
    if any(value not in {"0", "1"} for value in values):
        raise ValueError("SDK hook switches must be 0 or 1")
    hooks, install = (value == "1" for value in values)
    if install and not hooks:
        raise ValueError("InstallCodeAssets requires AVS_FLUTTER_SDK_HOOKS=1")
    return hooks, install


def build(root, target):
    work = root / target
    stage = read(work / "apple-cross729.json")
    app = work / "app"
    if (stage.get("target") != target or
            stage.get("status") != "runner-and-source-staged-not-built" or
            not (app / target / "Runner/Info.plist").is_file() or
            not (app / "lib/main.dart").is_file() or app.resolve() != app):
        raise RuntimeError(f"Expected an isolated {target} Runner in {work}")
    dest = work / "flutter_kernel"
    check_previous(dest, target)
    env = dict(os.environ)
    sdk_hooks_enabled, sdk_install_enabled = sdk_hook_mode(env)
    env.update(FLUTTER_ROOT=str(FLUTTER), PUB_CACHE=str(TOOLS / "pub-cache"),
               FLUTTER_SUPPRESS_ANALYTICS="true")
    env["PATH"] = os.pathsep.join([str(FLUTTER / "bin"),
                                  str(Path(os.environ["ProgramFiles"]) / "Git/cmd"), env["PATH"]])
    defines = ["AVS_NIJI_IOS705=true"] if target == "ios" and stage["trackerStaged"] else []
    version = read(CACHE / "flutter.version.json")
    revision = (CACHE / "engine.stamp").read_text().strip()
    engine = work / "engine/engine.json"
    if (version["engineRevision"] != revision or
            (engine.is_file() and read(engine)["revision"] != revision)):
        raise RuntimeError("The Flutter SDK, Dart kernel and engine must use the same revision")
    print(f"[{target}] Flutter {version['frameworkVersion']} release kernel + Metal assets", flush=True)
    with (work / "flutter-kernel.log").open("wb") as log:
        def run(args):
            log.write(("> " + subprocess.list2cmdline(args) + "\n").encode("utf8"))
            log.flush()
            return subprocess.run(args, cwd=app, env=env, stdout=log, stderr=subprocess.STDOUT)

        if run([*PUB, "--offline"]).returncode:
            run(PUB).check_returncode()
        hooks = native_hooks(app)
        with tempfile.TemporaryDirectory(dir=work, prefix="flutter-tmp-") as temp:
            temp = Path(temp)
            result = temp / "output"
            result.mkdir()
            run([*DART, HERE / "flutter_assets.dart", target, result, *defines]).check_returncode()
            shaders = verify(app, result)
            sdk_hook = verify_sdk_hook_result(result, sdk_hooks_enabled)
            usage = file_receipt(result, USAGE_FILE, "Flutter KernelSnapshot")
            sdk_json = (file_receipt(result, MANIFEST_FILE, "Flutter InstallCodeAssets")
                        if sdk_install_enabled else None)
            files = inventory(result)
            for receipt in (usage, sdk_hook, sdk_json):
                if receipt and files.get(receipt["path"]) != receipt["sha256"]:
                    raise RuntimeError("SDK output changed during kernel inventory")
            record = {
                "schema": 1, "target": target, "status": "release-kernel-and-assets",
                "source_manifest_sha256": stage["source_manifest_sha256"],
                "frameworkVersion": version["frameworkVersion"],
                "engineRevision": version["engineRevision"],
                "dartSdkVersion": version["dartSdkVersion"],
                "pubspec_lock_sha256": sha256(app / "pubspec.lock"),
                "defines": defines, "metalShaders": shaders,
                "pendingNativeCodeHooks": hooks,
                "sdkHookResult": sdk_hook,
                "sdkRecordedUses": usage,
                "sdkNativeAssetsJson": sdk_json,
                "nativeAssetsMode": ("sdk" if sdk_install_enabled else "wsl"),
                "runtimeVerified": False, "signed": False, "aot": False,
                "files": files,
            }
            verify_sdk_output(result, record)
            metadata = result / "kernel.json"
            if metadata.exists() or metadata.is_symlink():
                raise RuntimeError("Unexpected preexisting kernel metadata")
            metadata.write_text(json.dumps(record, indent=2) + "\n", encoding="utf8")
            publish_kernel(result, dest, temp / "previous", target)
    print(f"[{target}] {dest / 'app.dill'} ({len(shaders)} Metal shaders)", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("--target", choices=("ios", "macos"))
    args = parser.parse_args()
    root = args.root.resolve()
    failed = False
    for target in ([args.target] if args.target else ["ios", "macos"]):
        try:
            build(root, target)
        except (OSError, ValueError, KeyError, RuntimeError, subprocess.CalledProcessError) as exc:
            failed = True
            print(f"[{target}] {exc}\nLog: {root / target / 'flutter-kernel.log'}", file=sys.stderr)
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
