"""Validate thin Apple native asset dylibs before packaging."""
import struct
from pathlib import Path


def verify_macho(path, target, arch):
    data = Path(path).read_bytes()
    if len(data) < 32:
        raise ValueError('Truncated Mach-O')
    magic, cpu, _, kind, count, size, _, _ = struct.unpack_from('<8I', data)
    if magic != 0xfeedfacf or cpu != {'arm64': 0x100000c, 'x86_64': 0x1000007}[arch] or kind != 6:
        raise ValueError('Expected thin target Mach-O dylib')
    end = 32 + size
    if end > len(data) or count > size // 8:
        raise ValueError('Invalid Mach-O command table')
    pos = 32
    platforms = []
    for _ in range(count):
        if pos + 8 > end:
            raise ValueError('Truncated load command')
        cmd, n = struct.unpack_from('<II', data, pos)
        if n < 8 or n % 8 or pos + n > end:
            raise ValueError('Invalid load command size')
        if cmd == 0x32:
            if n < 24:
                raise ValueError('Invalid LC_BUILD_VERSION')
            platform, _, _, tools = struct.unpack_from('<4I', data, pos + 8)
            if 24 + tools * 8 != n:
                raise ValueError('Invalid build tool table')
            platforms.append(platform)
        pos += n
    if pos != end or platforms != [{'macos': 1, 'ios': 2}[target]]:
        raise ValueError('Wrong or missing Apple device platform')
    return {'architecture': arch, 'platform': target, 'size': len(data)}
