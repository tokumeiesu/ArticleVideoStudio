"""Package staged Rust archives as the AVSNative XCFramework for each Runner.

Windows usage: python -B AppleNext/xcframework.py RELEASE [--distro Ubuntu]
WSL LLVM independently extracts both macOS slices for a byte-for-byte check.
"""

import argparse
import json
from pathlib import Path
import plistlib
import re
import shutil
import struct
import subprocess
import tempfile

from rust_archive import sha256, verify_archive
from rust_cross import TARGETS, source_manifest, validate_staging


LIB = "libavs_ffi.a"
NAME = "AVSNative.xcframework"
PLATFORMS = {"macos": ("arm64", "x86_64"), "ios": ("arm64",)}


def write_universal(target, sources):
    # Rust's LLVM can be newer than WSL's LLVM. Construct the standard big-endian
    # FAT container directly so no tool has to reinterpret embedded LLVM IR.
    entries = []
    alignment = 14
    boundary = 1 << alignment
    end = 8 + 20 * len(sources)
    for arch, cpu, subtype in (("x86_64", 0x01000007, 3), ("arm64", 0x0100000C, 0)):
        start = (end + boundary - 1) & -boundary
        src = sources[arch]
        size = src.stat().st_size
        entries.append((src, cpu, subtype, start, size, alignment))
        end = start + size
    if end >= 2**32:
        raise ValueError("Static library requires FAT64")
    with target.open("xb") as dst:
        dst.write(struct.pack(">II", 0xCAFEBABE, len(entries)))
        for _, *fields in entries:
            dst.write(struct.pack(">5I", *fields))
        for src, _, _, start, size, _ in entries:
            dst.seek(start)
            with src.open("rb") as stream:
                shutil.copyfileobj(stream, dst)
            if dst.tell() != start + size:
                raise ValueError("Archive changed while copying")


def verify_universal(library, expected, distro, scratch):
    def wsl(*args):
        return subprocess.check_output(
            ["wsl.exe", "-d", distro, "--exec", *args], encoding="utf8", timeout=90
        ).strip()

    with library.open("rb") as stream:
        if struct.unpack(">II", stream.read(8)) != (0xCAFEBABE, 2):
            raise ValueError("Invalid FAT header")
        for arch, cpu, subtype in (("x86_64", 0x01000007, 3), ("arm64", 0x0100000C, 0)):
            kind, variant, start, size, align = struct.unpack(">5I", stream.read(20))
            if ((kind, variant) != (cpu, subtype) or align != 14 or start % (1 << align)
                    or size != expected[arch]["size"] or start + size > library.stat().st_size):
                raise ValueError(f"Invalid FAT entry for {arch}")
    src = wsl("wslpath", "-a", "-u", str(library))
    dst = wsl("wslpath", "-a", "-u", str(scratch))
    for arch in expected:
        leaf = f"check-{arch}.a"
        wsl("llvm-lipo", "-thin", arch, src, "-output", f"{dst}/{leaf}")
        if sha256(scratch / leaf) != expected[arch]["sha256"]:
            raise ValueError(f"Extracted {arch} library differs from original")


def inventory(folder):
    result = {}
    for path in folder.rglob("*"):
        if path.is_symlink():
            raise ValueError(f"Unexpected symlink: {path}")
        if path.is_file():
            result[path.relative_to(folder).as_posix()] = sha256(path)
    return result


def package(root, platform, reports, distro, manifest_path, expected):
    core = validate_staging(root, platform, manifest_path, expected)
    plugin = core.parent / "avs_native"
    destination = plugin / platform / NAME
    header = plugin / "include" / "avs_ffi.h"
    manifest = json.loads(manifest_path.read_bytes())
    if sha256(header) != manifest["files"]["Adapters/Apple/avs_native/include/avs_ffi.h"]:
        raise ValueError(f"{platform} header does not match AVS Next")
    api = {"_" + s for s in re.findall(r"\b(avs_next_\w+)\s*\(", header.read_text(encoding="utf8"))}
    sources, expected = {}, {}
    for triple, (osname, _) in TARGETS.items():
        if osname != platform:
            continue
        arch = "arm64" if triple.startswith("aarch64-") else "x86_64"
        path = core / "target" / triple / "release" / LIB
        actual = verify_archive(path, triple)
        if actual["sha256"] != reports[triple]["sha256"]:
            raise ValueError(f"Run rust_cross.py again for {triple}")
        missing = api.difference(actual["symbols"])
        if missing:
            raise ValueError(f"{triple} missing C API: {sorted(missing)}")
        sources[arch], expected[arch] = path, actual

    arches = PLATFORMS[platform]
    identifier = platform + "-" + "_".join(arches)
    metadata = {
        "CFBundlePackageType": "XFWK", "XCFrameworkFormatVersion": "1.0",
        "AvailableLibraries": [{
            "LibraryIdentifier": identifier, "LibraryPath": LIB, "HeadersPath": "Headers",
            "SupportedArchitectures": list(arches), "SupportedPlatform": platform,
        }],
    }
    with tempfile.TemporaryDirectory(dir=root, prefix="rust-package-") as tmp:
        scratch = Path(tmp)
        candidate = scratch / NAME
        base = candidate / identifier
        (base / "Headers").mkdir(parents=True)
        shutil.copyfile(header, base / "Headers" / header.name)
        info = candidate / "Info.plist"
        info.write_bytes(plistlib.dumps(metadata))
        if plistlib.loads(info.read_bytes()) != metadata:
            raise ValueError("XCFramework metadata did not round-trip")
        if platform == "macos":
            write_universal(base / LIB, sources)
            verify_universal(base / LIB, expected, distro, scratch)
        else:
            shutil.copyfile(sources["arm64"], base / LIB)
            if sha256(base / LIB) != expected["arm64"]["sha256"]:
                raise ValueError("iOS library copy mismatch")
        hashes = inventory(candidate)
        if not destination.exists():
            candidate.rename(destination)
        if destination.is_symlink() or inventory(destination) != hashes:
            raise ValueError(f"Different XCFramework exists at {destination}. Use a new release folder.")
    return {
        "path": destination.relative_to(root).as_posix(), "files": hashes,
        "architectures": list(arches), "header_symbols_checked": len(api),
        "slice_sha256": {name: data["sha256"] for name, data in expected.items()},
        "slice_check": "llvm-lipo -thin" if platform == "macos" else "direct copy",
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("release", type=Path)
    parser.add_argument("--distro", default="Ubuntu")
    parser.add_argument("--expected-source-sha256", required=True)
    args = parser.parse_args()
    root = args.release.resolve(strict=True)
    expected = args.expected_source_sha256
    manifest_path = source_manifest(root, expected)
    record = json.loads((root / "rust-cross.json").read_bytes())
    if (record["status"] != "rust-static-libraries-verified"
            or record["source_manifest_sha256"] != expected):
        raise ValueError("Build and verify the staged static libraries with rust_cross.py first")
    report = {
        "schema": 1, "source_manifest_sha256": expected,
        "runtimeVerified": False, "signed": False, "appLinked": False, "xcodeVerified": False,
        "targets": {},
    }
    for platform in PLATFORMS:
        entry = package(root, platform, record["targets"], args.distro, manifest_path, expected)
        print("Verified", entry["path"], *entry["architectures"], flush=True)
        report["targets"][platform] = entry
    report["status"] = "xcframework-archives-verified"
    tmp = root / "xcframework.json.tmp"
    tmp.write_text(json.dumps(report, indent=2), encoding="utf8")
    tmp.replace(root / "xcframework.json")


if __name__ == "__main__":
    main()
