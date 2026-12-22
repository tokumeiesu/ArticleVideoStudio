# SPDX-License-Identifier: GPL-3.0-only
"""Offline structural preflight for the AVS Next Google Play AAB; never submits it."""
import argparse
import hashlib
import re
import struct
import subprocess
import sys
from pathlib import Path, PurePosixPath
from xml.etree import ElementTree
from zipfile import ZipFile

ANDROID = '{http://schemas.android.com/apk/res/android}'
PREVIEW_ID = 'org.articlevideo.studio'
DEFAULT_NEXT_ID = 'org.articlevideo.next.avs_next'
MIN_TARGET_API = 36
MAX_VERSION_CODE = 2100000000
ALIGNMENT = 16 * 1024
# Release asset digest from https://api.github.com/repos/google/bundletool/releases/tags/1.18.3
# The asset was downloaded and independently hashed before pinning.
BUNDLETOOL_VERSION = '1.18.3'
BUNDLETOOL_SHA256 = 'a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29'


def capture(command):
    return subprocess.run(command, check=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True, encoding='utf8',
                          errors='replace', timeout=300).stdout


def manifest_info(xml, package):
    if package == PREVIEW_ID:
        raise ValueError('Use the separate Next package; the public Preview 4 package is not an upgrade target.')
    if not re.fullmatch(r'[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+', package):
        raise ValueError('Invalid expected application ID.')
    manifest = ElementTree.fromstring(xml)
    if manifest.tag != 'manifest' or manifest.get('package') != package:
        raise ValueError('AAB application ID does not match the expected Play Console ID.')
    sdk = manifest.find('uses-sdk')
    application = manifest.find('application')
    if sdk is None or application is None:
        raise ValueError('AAB does not declare SDK and application.')
    if application.get(ANDROID+'debuggable', 'false') != 'false' or application.get(ANDROID+'testOnly', 'false') != 'false':
        raise ValueError('Debuggable/test-only AAB rejected.')
    api = int(sdk.attrib[ANDROID+'targetSdkVersion'])
    version = int(manifest.attrib[ANDROID+'versionCode'])
    if api < MIN_TARGET_API:
        raise ValueError(f'Target API {api} is below {MIN_TARGET_API}.')
    if not 0 < version <= MAX_VERSION_CODE:
        raise ValueError('Invalid Play versionCode.')
    return api, version


def elf_check(blob, abi):
    sample = blob.read(64)
    if len(sample) < 52 or sample[:4] != b'\x7fELF' or sample[5] != 1:
        raise ValueError('Not a valid little-endian Android ELF.')
    cls = sample[4]
    machine = struct.unpack_from('<H', sample, 18)[0]
    expected = {'arm64-v8a': (2, 183), 'x86_64': (2, 62), 'armeabi-v7a': (1, 40), 'x86': (1, 3)}
    if expected.get(abi) != (cls, machine):
        raise ValueError('ELF header does not match the Android ABI.')
    if cls == 2:
        if len(sample) < 64:
            raise ValueError('Truncated ELF64 header.')
        start = struct.unpack_from('<Q', sample, 32)[0]
        size, count = struct.unpack_from('<HH', sample, 54)
        fmt = '<IIQQQQQQ'
    else:
        start = struct.unpack_from('<I', sample, 28)[0]
        size, count = struct.unpack_from('<HH', sample, 42)
        fmt = '<IIIIIIII'
    if size != struct.calcsize(fmt) or not 0 < count < 1024 or not len(sample) - 12 <= start <= 65536:
        raise ValueError('Unsupported ELF program-header layout.')
    blob.seek(start)
    segments = 0
    for _ in range(count):
        entry = blob.read(size)
        if len(entry) != size:
            raise ValueError('Truncated program header.')
        parts = struct.unpack(fmt, entry)
        if parts[0] == 1:  # PT_LOAD
            segments += 1
            offset, address = parts[2:4] if cls == 2 else parts[1:3]
            alignment = parts[7]
            if cls == 2 and (alignment < ALIGNMENT or alignment & (alignment - 1) or
                             offset % alignment != address % alignment):
                raise ValueError('64-bit ELF PT_LOAD is not aligned for 16 KB pages.')
    if not segments:
        raise ValueError('ELF has no loadable segment.')


def inspect_bundle(aab):
    with ZipFile(aab) as archive:
        names, abis = set(), set()
        count = 0
        for entry in archive.infolist():
            name = entry.filename
            canonical = PurePosixPath(name).as_posix()
            if (name in names or canonical != name.rstrip('/') or name.startswith('/') or
                    '\\' in name or ':' in name or '..' in PurePosixPath(name).parts):
                raise ValueError('Duplicate or unsafe ZIP entry.')
            names.add(name)
            m = re.fullmatch(r'[^/]+/lib/([^/]+)/[^/]+\.so', name)
            if m:
                abi = m.group(1)
                try:
                    with archive.open(entry) as stream:
                        elf_check(stream, abi)
                except (ValueError, struct.error) as exc:
                    raise ValueError(f'{name}: {exc}') from exc
                abis.add(abi)
                count += 1
        required = {'BundleConfig.pb', 'base/manifest/AndroidManifest.xml'}
        if not required.issubset(names):
            raise ValueError('Not an Android App Bundle.')
        if 'arm64-v8a' not in abis or ('x86' in abis and 'x86_64' not in abis):
            raise ValueError('Missing 64-bit native ABI counterpart.')
    return count


def signer_present(verbose):
    # jarsigner verbose is forced to English. AABs are JAR-signed; apksigner is for APKs.
    if not re.search(r'(?mi)^jar verified\.$', verbose.strip()):
        raise ValueError('JAR signature did not verify.')
    if re.search(r'(?mi)\bunsigned entries\b|^\s*[^\n]*\?\s+\d+\s', verbose):
        raise ValueError('AAB contains entries not covered by a signer.')
    if re.search(r'(?mi)certificate has expired|certificate is not yet valid', verbose):
        raise ValueError('AAB signing certificate is expired or not yet valid.')


def fingerprints(report):
    found = re.findall(r'(?mi)^\s*SHA256:\s*([0-9a-f:]{64,95})\s*$', report)
    return {x.replace(':', '').upper() for x in found}


def bundle_digest(file):
    with file.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def evaluate(aab, bundletool, signer, package, floor=None, jdk_bin=None, run=capture):
    aab, bundletool = Path(aab).resolve(strict=True), Path(bundletool).resolve(strict=True)
    if not aab.is_file() or aab.suffix.lower() != '.aab' or not bundletool.is_file() or bundletool.suffix.lower() != '.jar':
        raise ValueError('Provide an AAB file and the official bundletool-all JAR.')
    if bundle_digest(bundletool) != BUNDLETOOL_SHA256:
        raise ValueError(f'bundletool SHA-256 does not match official release {BUNDLETOOL_VERSION}.')
    signer = signer.replace(':', '').strip().upper()
    if not re.fullmatch(r'[0-9A-F]{64}', signer):
        raise ValueError('Expected upload certificate SHA-256 fingerprint required.')
    def tool(name):
        if not jdk_bin:
            return name
        import os
        return str(Path(jdk_bin).resolve(strict=True) / (name + ('.exe' if os.name == 'nt' else '')))
    sha = bundle_digest(aab)
    count = inspect_bundle(aab)
    common = [tool('java'), '-jar', str(bundletool)]
    bundle = '--bundle='+str(aab)
    run([*common, 'validate', bundle])
    api, version = manifest_info(run([*common, 'dump', 'manifest', bundle, '--module=base']), package)
    if floor is not None and version <= floor:
        raise ValueError(f'versionCode {version} must exceed previous Play upload {floor}.')
    config = run([*common, 'dump', 'config', bundle])
    if not re.search(r'\bPAGE_ALIGNMENT_16K\b', config):
        raise ValueError('AAB does not advertise PAGE_ALIGNMENT_16K.')
    lang = ['-J-Duser.language=en', '-J-Duser.country=US']
    signer_present(run([tool('jarsigner'), *lang, '-verify', '-verbose', str(aab)]))
    certs = run([tool('keytool'), *lang, '-printcert', '-jarfile', str(aab)])
    if re.search(r'(?i)CN\s*=\s*Android Debug(?:\s*[,\n]|$)', certs):
        raise ValueError('Android debug signing certificate rejected.')
    if fingerprints(certs) != {signer}:
        raise ValueError('Single expected upload certificate required; certificate mismatch.')
    if bundle_digest(aab) != sha:
        raise ValueError('AAB changed during preflight.')
    return dict(applicationId=package, targetSdk=api, versionCode=version, nativeLibraries=count, sha256=sha)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('aab', type=Path)
    p.add_argument('--bundletool', required=True, type=Path, help=f'official bundletool-all {BUNDLETOOL_VERSION} JAR, checked by SHA-256')
    p.add_argument('--upload-cert-sha256', required=True)
    p.add_argument('--application-id', default=DEFAULT_NEXT_ID)
    p.add_argument('--previous-play-version-code', type=int)
    p.add_argument('--jdk-bin', type=Path)
    a = p.parse_args()
    try:
        result = evaluate(a.aab, a.bundletool, a.upload_cert_sha256, a.application_id,
                          a.previous_play_version_code, a.jdk_bin)
    except (OSError, ValueError, KeyError, ElementTree.ParseError, subprocess.SubprocessError) as exc:
        print(f'FAIL: {exc}', file=sys.stderr)
        return 1
    from json import dumps
    print(dumps(result, ensure_ascii=False))
    print('PASS: local artifact checks only. No upload, Play review, or device validation.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
