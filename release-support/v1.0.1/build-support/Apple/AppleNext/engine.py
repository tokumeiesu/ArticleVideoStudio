"""Fetch the exact release engines and retain framework symlinks for extraction in WSL."""
import argparse
import copy
import hashlib
import json
import os
import struct
import tempfile
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
TC = ROOT / 'UniversalManager/Toolchains/Next'
REV = '95122026668d749d712dbdb069255e7385e5029f'
SOURCES = {
    'macos': ('darwin-x64-release/framework.zip',
              '242106823031f0f739ff83fc910d57d77887cf379f4d7645acf48202f3e63c27',
              'FlutterMacOS.xcframework/macos-arm64_x86_64/', 'FlutterMacOS'),
    'ios': ('ios-release/artifacts.zip',
            '5abf16a0a11c722414637b7e0bf448c4bb81cbe648f041786b99a4eec9ce1bed',
            'Flutter.xcframework/ios-arm64/', 'Flutter'),
}


def sha(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def download(rel, digest):
    current = (TC / 'flutter/bin/cache/engine.stamp').read_text().strip()
    if current != REV:
        raise RuntimeError('Flutter engine changed. Verify matching source archives and Dart revision first.')
    cache = TC / 'AppleCross' / REV
    cache.mkdir(parents=True, exist_ok=True)
    archive = cache / rel.replace('/', '-')
    if not archive.exists():
        url = f'https://storage.googleapis.com/flutter_infra_release/flutter/{REV}/{rel}'
        with tempfile.TemporaryDirectory(dir=cache) as tmp:
            data = Path(tmp) / 'download'
            urllib.request.urlretrieve(url, data)
            if sha(data) != digest:
                raise ValueError(f'Invalid engine download: {rel}')
            os.replace(data, archive)
    if sha(archive) != digest:
        raise ValueError(f'Unexpected engine bytes: {archive}')
    return archive


def verify_macho(data, target, expected):
    """Reject simulator slices, executables, missing platforms and unexpected architectures."""
    if data[:4] == bytes.fromhex('cafebabe'):
        count = struct.unpack_from('>I', data, 4)[0]
        if count != len(expected):
            raise ValueError('Incorrect fat Mach-O slice count')
        slices = [struct.unpack_from('>IIIII', data, 8 + 20 * i) for i in range(count)]
    else:
        slices = [(None, 0, 0, len(data), 0)]
    found = {}
    for outer_cpu, _, offset, size, _ in slices:
        b = memoryview(data)[offset:offset + size]
        magic, cpu, _, kind, count, total = struct.unpack_from('<6I', b)
        if magic != 0xfeedfacf or kind != 6 or len(b) != size or outer_cpu not in (None, cpu):
            raise ValueError('Invalid Mach-O dylib')
        arch = {0x100000c: 'arm64', 0x1000007: 'x86_64'}[cpu]
        pos = 32
        for _ in range(count):
            cmd, length = struct.unpack_from('<II', b, pos)
            if length < 8 or pos + length > len(b):
                raise ValueError('Corrupt Mach-O load command')
            if cmd == 50:  # LC_BUILD_VERSION
                platform, version = struct.unpack_from('<II', b, pos + 8)
                if arch in found or platform != {'macos': 1, 'ios': 2}[target]:
                    raise ValueError('Duplicate slice or wrong Apple platform')
                found[arch] = f'{version >> 16}.{(version >> 8) & 255}'
            pos += length
        if pos != 32 + total:
            raise ValueError('Bad Mach-O command table length')
    if set(found) != set(expected):
        raise ValueError(f'Expected {expected}, got {found}')
    return found


def prepare(out, target):
    rel, digest, prefix, name = SOURCES[target]
    archive = download(rel, digest)
    dest = out / target / 'engine'
    dest.mkdir(parents=True, exist_ok=True)
    result = dest / (name + '.framework.zip')
    with zipfile.ZipFile(archive) as src:
        binary = prefix + name + '.framework/' + ('Versions/A/' if target == 'macos' else '') + name
        arch = verify_macho(src.read(binary), target, ['arm64', 'x86_64'] if target == 'macos' else ['arm64'])
        with tempfile.TemporaryDirectory(dir=dest) as tmp:
            package = Path(tmp) / 'framework.zip'
            with zipfile.ZipFile(package, 'w') as z:
                for item in src.infolist():
                    if item.filename.startswith(prefix + name + '.framework/'):
                        info = copy.copy(item)
                        info.filename = item.filename[len(prefix):]
                        z.writestr(info, src.read(item))
            os.replace(package, result)
    record = dict(target=target, revision=REV, archive=rel, archiveSHA256=digest,
                  minimumOS=arch, package=result.name, sha256=sha(result))
    (dest / 'engine.json').write_text(json.dumps(record, indent=2), encoding='utf-8')
    print(target, name, arch, result, flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    for os_name in SOURCES:
        prepare(args.output.resolve(), os_name)
