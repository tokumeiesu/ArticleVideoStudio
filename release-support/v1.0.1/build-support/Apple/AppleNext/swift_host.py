"""WSL only. Install the matching signed Swift release without changing shell profiles."""
import json
import os
import platform
import sys
import tempfile
from pathlib import Path


def main():
    manager = Path(__file__).resolve().parents[4] / 'UniversalManager'
    info = json.loads((manager / 'current.json').read_text(encoding='utf-8'))
    kit = manager / 'Releases' / f"{info['sequence']}-{info['version']}" / 'AppleKit'
    sys.path.insert(0, str(kit))
    import swift_setup as swift
    if os.geteuid() == 0:
        raise RuntimeError('Run as the regular WSL user')
    release = platform.freedesktop_os_release()
    if release['ID'] != 'ubuntu' or release['VERSION_ID'] != '26.04':
        swift.select(swift.ensure())
        return
    if swift.VERSION != '6.4.3' or platform.machine() != 'x86_64':
        raise RuntimeError('This setup supports Swift 6.4.3 on x86_64 Ubuntu 26.04')
    target = swift.managed()
    if target.exists():
        swift.select(swift.probe(target / 'usr/bin'))
        return
    cache = target.parent / 'downloads'
    cache.mkdir(parents=True, exist_ok=True)
    url = ('https://download.swift.org/swift-6.4.3-release/ubuntu2604/'
           'swift-6.4.3-RELEASE/swift-6.4.3-RELEASE-ubuntu26.04.tar.gz')
    archive = cache / 'swift-6.4.3-26.tar.gz'
    sig = cache / (archive.name + '.sig')
    key = cache / 'swift-6.x.asc'
    with tempfile.TemporaryDirectory(prefix='swift-temp-', dir=target.parent) as t:
        tmp = Path(t)
        for remote, local in [(url, archive), (url + '.sig', sig), (swift.KEY_URL, key)]:
            if not local.exists():
                swift.download(remote, tmp / local.name)
                (tmp / local.name).rename(local)
        keys = tmp / 'keys'
        keys.mkdir(mode=0o700)
        gpg = ['gpg', '--batch', '--no-tty', '--homedir', keys]
        swift.run(gpg + ['--import', key])
        swift.verify_status(swift.run(gpg + ['--status-fd', '1', '--verify', sig, archive], capture=True))
        print('[PASS] Swift 6.x release signature verified', flush=True)
        stage = tmp / 'stage'
        stage.mkdir()
        swift.run(['tar', '-xzf', archive, '--strip-components=1', '--no-same-owner', '-C', stage])
        swift.probe(stage / 'usr/bin')
        stage.rename(target)
        swift.select(swift.probe(target / 'usr/bin'))


if __name__ == '__main__':
    main()
