"""Build Rust/Metal static libraries from the staged AVS Next Apple runners.

Windows usage: python -B AppleNext/rust_cross.py <Apple release directory> --expected-source-sha256 <Manager job hash>
Use --verify-only to inspect existing binaries without installing or compiling.
"""

import argparse
import hashlib
import tempfile
import stat
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys

from rust_archive import sha256, verify_archive

BASE = Path(__file__).resolve().parents[4]
TOOLS = BASE / "UniversalManager" / "Toolchains" / "Next"
BIN = TOOLS / "cargo" / "bin"
def source_manifest(root, expected):
    snapshot = root / "Source"
    manifest = snapshot / "NEXT-MANIFEST.json"
    if (not re.fullmatch(r"[0-9a-f]{64}", expected)
            or not ordinary(snapshot) or not ordinary(manifest)
            or manifest.resolve(strict=True).parent != snapshot
            or sha256(manifest) != expected):
        raise ValueError("Apple Rust source snapshot does not match Manager build identity")
    return manifest
HOST = "stable-x86_64-pc-windows-gnu"
TARGETS = {
    "aarch64-apple-darwin": ("macos", "arm64-apple-macos12.0"),
    "aarch64-apple-ios": ("ios", "arm64-apple-ios16.0"),
    "x86_64-apple-darwin": ("macos", "x86_64-apple-macos12.0"),
}
ZIG = "0.14.1"


def validate_staging(root, platform, manifest, expected):
    stage = (root / platform).resolve(strict=True)
    if stage.parent != root or (stage / "Core").resolve(strict=True).parent != stage:
        raise ValueError("Expected a staged Core directory under the release root")
    receipt = json.loads((stage / "apple-cross729.json").read_bytes())
    if receipt["target"] != platform or receipt["source_manifest_sha256"] != expected:
        raise ValueError(f"{stage} does not match the active AVS Next source")
    hashes = json.loads(manifest.read_bytes())["files"]
    for name, expected in hashes.items():
        if name.startswith("Core/") and sha256(stage / name) != expected:
            raise ValueError(f"Staged source mismatch: {platform}/{name}")
    return stage / "Core"


def install_tools(root):
    if os.name != "nt":
        raise ValueError("This build uses Universal Manager's Windows Rust installation")
    cargo_home = TOOLS / "cargo"
    zig_home = root / "rust-tools" / "ziglang"
    env = dict(os.environ, CARGO_HOME=str(cargo_home), RUSTUP_HOME=str(TOOLS / "rustup"))
    env["PATH"] = os.pathsep.join([str(cargo_home / "bin"), str(zig_home), env["PATH"]])
    # The host toolchain is local to this invocation. Windows build scripts and
    # procedural macros run with its bundled linker, even when MSVC is absent.
    if not (TOOLS / "rustup" / "toolchains" / HOST / "bin" / "rustc.exe").exists():
        subprocess.run([BIN / "rustup.exe", "toolchain", "install", HOST, "--profile", "minimal",
                        "--no-self-update"], check=True, env=env)
    installed = subprocess.check_output(
        [BIN / "rustup.exe", "target", "list", "--toolchain", HOST, "--installed"], text=True, env=env
    ).splitlines()
    missing = [t for t in TARGETS if t not in installed]
    if missing:
        subprocess.run([BIN / "rustup.exe", "target", "add", "--toolchain", HOST, *missing],
                       check=True, env=env)
    if not (zig_home / "zig.exe").exists():
        subprocess.run([sys.executable, "-m", "pip", "install", "--target", str(zig_home.parent),
                        "--disable-pip-version-check", "--no-input", "--only-binary=:all:", "--no-deps",
                        "--no-compile", "ziglang==" + ZIG], check=True, env=env)
    if subprocess.check_output([zig_home / "zig.exe", "version"], env=env, text=True).strip() != ZIG:
        raise ValueError("Unexpected Zig compiler")
    env["PIP_NO_INPUT"]="1"
    return env


def build(root, core, env, triple, clang_target):
    # objc_exception is the sole native dependency compiled at this stage.
    # Use Clang's Apple target and Zig's bundled Objective-C declarations.
    # Full SDK/framework headers are still required to build the application.
    inc = str(root) + "/rust-tools/ziglang/lib"
    flags = f"--target={clang_target} -fobjc-exceptions -fexceptions -O3"
    local = dict(env, CARGO_TARGET_DIR=str(core / "target"), TARGET_CC="zig clang",
                 TARGET_AR="zig ar", CRATE_CC_NO_DEFAULTS="1",
                 MACOSX_DEPLOYMENT_TARGET="12.0", IPHONEOS_DEPLOYMENT_TARGET="16.0")
    if any(c.isspace() for c in inc):
        inc = inc.replace("\\", "/")
        local["CC_SHELL_ESCAPED_FLAGS"] = "1"
        flags += f' -isystem"{inc}/include" -isystem"{inc}/libc/include/any-macos-any"'
    else:
        flags += f" -isystem{inc}/include -isystem{inc}/libc/include/any-macos-any"
    local["TARGET_CFLAGS"] = flags
    cargo = [BIN / "cargo.exe", "+" + HOST]
    lock = core / "Cargo.lock"
    if not lock.exists():
        sibling = root / "macos" / "Core" / "Cargo.lock"
        if sibling.is_file():
            shutil.copyfile(sibling, lock)
        else:
            subprocess.run([*cargo, "generate-lockfile"], cwd=core, env=local, check=True)
    if sha256(lock) != sha256(root / "macos" / "Core" / "Cargo.lock"):
        raise ValueError("The staged Cargo.lock files differ")
    command = [*cargo, "rustc", "--locked", "-p", "avs_ffi", "--target", triple,
               "--release", "--crate-type", "staticlib", "-j", "8"]
    log = root / f"rust-{triple}.log"
    print("Building", triple, "->", log.name, flush=True)
    with log.open("wb") as output:
        result = subprocess.run(command, cwd=core, env=local, stdout=output,
                                stdin=subprocess.DEVNULL, stderr=subprocess.STDOUT)
    if result.returncode:
        raise RuntimeError(f"Cargo exited {result.returncode}. See {log}")


def ordinary(path):
    info=path.lstat()
    return not (getattr(info,'st_file_attributes',0) & stat.FILE_ATTRIBUTE_REPARSE_POINT) and not path.is_symlink()


def restore_or_build(root, core, env, triple, clang_target, rustc, manifest):
    """Reuse only a verified static archive of the same canonical Core and tools."""
    lock=core/'Cargo.lock'
    dest=core/'target'/triple/'release/libavs_ffi.a'
    if not lock.is_file():
        build(root,core,env,triple,clang_target)
        return 'built'
    compiler=root/'rust-tools/ziglang/zig.exe'
    sources=json.loads(manifest.read_bytes())['files']
    inputs={'schema':1,'source':{n:h for n,h in sources.items() if n.startswith('Core/')},
            'buildScript':sha256(Path(__file__)),'lock':sha256(lock),'rustc':rustc,
            'zig':sha256(compiler),'target':triple,'clang':clang_target,
            'flags':{k:v for k,v in env.items() if k.startswith(('CARGO_','RUST','CC','AR','TARGET_','MACOSX_','IPHONEOS_'))}}
    key=hashlib.sha256(json.dumps(inputs,sort_keys=True).encode()).hexdigest()
    cache=TOOLS/'BuildCache'/'AppleRustArchives-v1'
    cached=cache/(key+'.a')
    receipt=cache/(key+'.sha256')
    def available():
        for parent in (TOOLS,cache.parent,cache):
            parent.mkdir(exist_ok=True)
            if not ordinary(parent) or not parent.is_dir():
                raise ValueError('Unsafe Apple Rust cache path')
    try:
        available()
        if ordinary(cached) and ordinary(receipt) and cached.is_file() and receipt.is_file():
            expected=receipt.read_text().strip()
            dest.parent.mkdir(parents=True,exist_ok=True)
            with tempfile.TemporaryDirectory(dir=dest.parent) as temp:
                candidate=Path(temp)/'libavs_ffi.a'
                shutil.copyfile(cached,candidate)
                if sha256(candidate)==expected:
                    verify_archive(candidate,triple)
                    os.replace(candidate,dest)
                    print('[CACHE] Verified Apple Rust archive',triple,flush=True)
                    return 'cache'
    except (OSError,ValueError,RuntimeError):
        pass
    build(root,core,env,triple,clang_target)
    verify_archive(dest,triple)
    try:
        available()
        with tempfile.TemporaryDirectory(dir=cache) as temp:
            temp=Path(temp)
            archive=temp/'output.a'
            digest=temp/'output.sha256'
            shutil.copyfile(dest,archive)
            digest.write_text(sha256(archive)+'\n')
            os.replace(archive,cached)
            os.replace(digest,receipt)
    except (OSError,ValueError) as exc:
        print('[WARN] Apple Rust cache not written:',exc,flush=True)
    return 'built'

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("release", type=Path)
    parser.add_argument("--verify-only", action="store_true")
    parser.add_argument("--expected-source-sha256", required=True)
    args = parser.parse_args()
    root = args.release.resolve(strict=True)
    manifest = source_manifest(root, args.expected_source_sha256)
    cores = {name: validate_staging(root, name, manifest, args.expected_source_sha256) for name in ("macos", "ios")}
    env = None if args.verify_only else install_tools(root)
    report = {
        "schema": 1, "status": "incomplete", "source_manifest_sha256": args.expected_source_sha256,
        "targets": {}, "runtimeVerified": False, "signed": False, "appLinked": False,
    }
    if env is not None:
        report.update(rustc=subprocess.check_output(
            [BIN / "rustc.exe", "+" + HOST, "--version"], env=env, text=True
        ).strip(), host=HOST, zig=ZIG)
    identity = subprocess.check_output([BIN / "rustc.exe", "+" + HOST, "-vV"], env=env, text=True).strip() if env else ""
    errors = {}
    dest = root / "rust-cross.json"
    for triple, (platform, clang_target) in TARGETS.items():
        core = cores[platform]
        try:
            origin = restore_or_build(root, core, env, triple, clang_target, identity, manifest) if env else "verify-only"
            path = core / "target" / triple / "release" / "libavs_ffi.a"
            entry = verify_archive(path, triple)
            entry.update(origin=origin,path=path.relative_to(root).as_posix(), cargo_lock_sha256=sha256(core / "Cargo.lock"))
            report["targets"][triple] = entry
            print("Verified", triple, entry["objects"], "Mach-O objects,", len(entry["symbols"]),
                  "exported AVS symbols", flush=True)
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
            errors[triple] = str(exc)
            print(triple, exc, file=sys.stderr, flush=True)
        report["errors"] = errors
        if len(report["targets"]) == len(TARGETS):
            report["status"] = "rust-static-libraries-verified"
        if not args.verify_only:
            tmp = dest.with_suffix(".json.tmp")
            tmp.write_text(json.dumps(report, indent=2), encoding="utf8")
            tmp.replace(dest)
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
