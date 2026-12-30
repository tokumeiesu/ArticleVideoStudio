"""Check Apple Rust static libraries without relying on Xcode tools."""

from collections import Counter
from hashlib import file_digest
import mmap
from pathlib import Path
import struct


REQUIRED = {
    "_avs_next_abi_version", "_avs_next_open", "_avs_next_call", "_avs_next_free",
    "_avs_next_close", "_avs_next_pcm_open_repeat", "_avs_next_apple_midi",
    "_avs_next_gpu_apple_present",
}


def sha256(path: Path) -> str:
    with path.open("rb") as stream:
        return file_digest(stream, "sha256").hexdigest()


def _members(buf):
    if buf[:8] != b"!<arch>\n":
        raise ValueError("Expected a regular ar archive")
    offset = 8
    while offset < len(buf):
        header = buf[offset:offset + 60]
        if len(header) != 60 or header[58:] != b"\x60\n":
            raise ValueError("Invalid ar member header")
        size = int(header[48:58].strip())
        body = offset + 60
        end = body + size
        name = header[:16].rstrip()
        if size < 0 or end > len(buf):
            raise ValueError("Truncated ar member")
        if name.startswith(b"#1/"):
            width = int(name[3:])
            if not 0 < width <= size:
                raise ValueError("Invalid BSD ar name")
            name = buf[body:body + width].rstrip(b"\0")
            body += width
        if name not in (b"/", b"//", b"/SYM64/", b"__.SYMDEF", b"__.SYMDEF SORTED"):
            yield name.decode("utf8", errors="replace"), body, end
        offset = end + (size & 1)
    if offset != len(buf):
        raise ValueError("Missing ar alignment padding")


def _object(buf, start, end, cpu, platform):
    if end - start < 32:
        raise ValueError("Short Mach-O header")
    magic, machine, _, kind, count, size = struct.unpack_from("<6I", buf, start)
    if (magic, machine, kind) != (0xFEEDFACF, cpu, 1):
        raise ValueError(f"Unexpected Mach-O header {magic:#x}, {machine:#x}, {kind}")
    off = start + 32
    if off + size > end:
        raise ValueError("Invalid Mach-O load command table")
    commands_end = off + size
    version = None
    symbols = set()
    for _ in range(count):
        if off + 8 > commands_end:
            raise ValueError("Missing load command")
        cmd, length = struct.unpack_from("<II", buf, off)
        if length < 8 or off + length > commands_end:
            raise ValueError("Invalid Mach-O load command size")
        if cmd in (0x32, 0x24, 0x25):  # LC_BUILD_VERSION and older LC_VERSION_MIN_*
            if cmd == 0x32:
                os_id, minimum = struct.unpack_from("<II", buf, off + 8)
            else:
                os_id = 1 if cmd == 0x24 else 2
                minimum, = struct.unpack_from("<I", buf, off + 8)
            if os_id != platform:
                raise ValueError(f"Unexpected Mach-O platform {os_id}")
            version = f"{minimum >> 16}.{minimum >> 8 & 255}.{minimum & 255}"
        if cmd == 2:  # LC_SYMTAB, include only externally visible section definitions.
            sym, nsyms, strings, length_strings = struct.unpack_from("<4I", buf, off + 8)
            if start + sym + 16 * nsyms > end or start + strings + length_strings > end:
                raise ValueError("Mach-O symbols out of range")
            for pos in range(start + sym, start + sym + 16 * nsyms, 16):
                idx, flags = struct.unpack_from("<IB", buf, pos)
                if flags != 0x0F:
                    continue
                if idx >= length_strings:
                    raise ValueError("Invalid Mach-O symbol name")
                at = start + strings + idx
                if buf[at:at + 10] != b"_avs_next_":
                    continue
                nul = buf.find(b"\0", at, start + strings + length_strings)
                if nul < 0:
                    raise ValueError("Unterminated symbol")
                symbols.add(buf[at:nul].decode("ascii"))
        off += length
    if off != commands_end or version is None:
        raise ValueError("No complete Apple deployment information")
    return version, symbols


def verify_archive(path: Path, triple: str) -> dict:
    cpu = 0x0100000C if triple.startswith("aarch64-") else 0x01000007
    platform = 2 if triple.endswith("-ios") else 1
    versions = Counter()
    exports = set()
    with path.open("rb") as source, mmap.mmap(source.fileno(), 0, access=mmap.ACCESS_READ) as buf:
        for name, start, end in _members(buf):
            try:
                version, names = _object(buf, start, end, cpu, platform)
            except (struct.error, ValueError) as exc:
                raise ValueError(f"{name}: {exc}") from exc
            versions[version] += 1
            exports.update(names)
    if REQUIRED - exports:
        raise ValueError(f"Missing FFI definitions: {sorted(REQUIRED - exports)}")
    minimum = (16, 0, 0) if platform == 2 else (12, 0, 0)
    if max(tuple(map(int, v.split("."))) for v in versions) != minimum:
        raise ValueError(f"Unexpected maximum deployment target: {versions}")
    return {
        "sha256": sha256(path), "size": path.stat().st_size,
        "objects": sum(versions.values()), "deployment_versions": dict(versions),
        "machine": hex(cpu), "platform": "ios" if platform == 2 else "macos",
        "symbols": sorted(exports),
    }
