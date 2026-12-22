#!/usr/bin/env python3
"""Bounded INP2 DataNode and PMDE variable-length GPU-weld reference checks."""
from pathlib import Path
import struct
import zlib

ROOT = Path(__file__).resolve().parents[1]


def tag(kind, metadata=0):
    return struct.pack('<I', (metadata << 8) | kind)


def pad(data):
    return data + b'\0' * ((-len(data)) & 3)


def node(value):
    if value is None:
        return tag(0)
    if isinstance(value, bool):
        return tag(1) + struct.pack('<I', int(value))
    if isinstance(value, int):
        return tag(2) + struct.pack('<i', value)
    if isinstance(value, float):
        return tag(4) + struct.pack('<f', value)
    if isinstance(value, str):
        raw = value.encode()
        return tag(5, len(raw)) + pad(raw)
    if isinstance(value, bytes):
        raw = value
        return tag(6, len(raw)) + pad(raw) + struct.pack('>I', zlib.crc32(raw))
    if isinstance(value, list):
        return tag(0x10, len(value)) + b''.join(node(x) for x in value) + tag(0x11)
    if isinstance(value, dict):
        body = b''
        for key, val in value.items():
            raw = key.encode()
            body += tag(0xF0, len(raw)) + pad(raw) + node(val)
        return tag(0x12, len(value)) + body + tag(0x13)
    raise TypeError(type(value))


def decode(data, pos=0):
    word, = struct.unpack_from('<I', data, pos); pos += 4
    kind, meta = word & 255, word >> 8
    if kind == 0:
        return None, pos
    if kind == 1:
        v, = struct.unpack_from('<I', data, pos); return bool(v), pos + 4
    if kind == 2:
        v, = struct.unpack_from('<i', data, pos); return v, pos + 4
    if kind == 4:
        v, = struct.unpack_from('<f', data, pos); return v, pos + 4
    if kind in (5, 6):
        if meta == 0xFFFFFF:
            meta, = struct.unpack_from('<I', data, pos); pos += 4
        raw = data[pos:pos + meta]; pos += (meta + 3) & ~3
        if kind == 5:
            return raw.decode(), pos
        crc, = struct.unpack_from('>I', data, pos); pos += 4
        assert crc == zlib.crc32(raw)
        return raw, pos
    if kind == 0x10:
        values = []
        for _ in range(meta):
            v, pos = decode(data, pos); values.append(v)
        end, = struct.unpack_from('<I', data, pos); pos += 4
        assert end == 0x11
        return values, pos
    if kind == 0x12:
        values = {}
        for _ in range(meta):
            key_tag, = struct.unpack_from('<I', data, pos); pos += 4
            assert key_tag & 255 == 0xF0
            n = key_tag >> 8
            key = data[pos:pos + n].decode(); pos += (n + 3) & ~3
            value, pos = decode(data, pos); values[key] = value
        end, = struct.unpack_from('<I', data, pos); pos += 4
        assert end == 0x13
        return values, pos
    raise ValueError(kind)


def main():
    # Published CRC byte order example (ISO 3309 / CRC-32).
    assert struct.pack('>I', zlib.crc32(b'Hello, world!')) == bytes.fromhex('ebe6c6e6')
    payload = b'TRNSRTS2' + node({
        'INP_SECT': {'name': 'AVS', 'visible': True, 'scale': 1.25, 'opaque': bytes([0, 1, 2, 255])},
        'TEX_SECT': [{'format': 0, 'data': bytes([137, 80, 78, 71])}],
        'EXT_SECT': {'com.example.avs': bytes([9, 8, 7])},
    })
    root, end = decode(payload, 8)
    assert end == len(payload) and root['INP_SECT']['opaque'] == bytes([0, 1, 2, 255])
    assert root['TEX_SECT'][0]['format'] == 0 and root['EXT_SECT']['com.example.avs'] == bytes([9, 8, 7])
    corrupt = bytearray(payload); blob_at = payload.find(bytes([9, 8, 7])); corrupt[blob_at + 4] ^= 1
    try:
        decode(corrupt, 8)
    except Exception:
        pass
    else:
        raise AssertionError('corrupt CRC accepted')

    # PMDE has the same draw-major planes as PMDD, then a count + vec4 array
    # for every geometry. Its payload is variable-length, not 160 fixed terms.
    count = 161
    dynamic = struct.pack('<I', count) + struct.pack('<' + 'f' * (count * 4), *([0.0, 0.0, 0.5, 0.0] * count)) + struct.pack('<II', 0, 0)
    body = bytes(8 * 12 + 3 * 24)
    grids = bytearray(3 * 16 * 4); struct.pack_into('<f', grids, 0, float(count)); struct.pack_into('<f', grids, 12, 13.0)
    planes = bytes(3 * 40 * 4 + 3 * 144 * 4 + 3 * 640 * 4)
    packet = b'PMDE' + struct.pack('<QII', 7, 320, 180) + body + grids + planes + dynamic
    count_offset = 20 + len(body) + len(grids) + len(planes)
    assert packet[:4] == b'PMDE'
    assert struct.unpack_from('<I', packet, count_offset)[0] == count
    assert len(dynamic) == 4 + count * 16 + 8

    codec = (ROOT / 'Flutter/lib/inp2_codec733.dart').read_text()
    doc = (ROOT / 'Flutter/lib/puppet_document.dart').read_text()
    affine = (ROOT / 'Flutter/lib/puppet_affine659.dart').read_text()
    weld = (ROOT / 'Flutter/lib/puppet_weld_gpu694.dart').read_text()
    welding = (ROOT / 'Flutter/lib/puppet_welding673.dart').read_text()
    mesh = (ROOT / 'Core/avs_core/src/puppet_mesh653.rs').read_text()
    gpu = (ROOT / 'Core/avs_core/src/gpu_puppet653.rs').read_text()
    shader = (ROOT / 'Core/avs_core/src/gpu_puppet653.wgsl').read_text()
    cache = (ROOT / 'Core/avs_core/src/gpu_resource_cache713.rs').read_text()
    docks = (ROOT / 'Flutter/lib/puppet_docks.dart').read_text()
    main = (ROOT / 'Flutter/lib/main.dart').read_text()
    picker = (ROOT / 'Flutter/lib/responsive_file_picker590.dart').read_text()
    pose = (ROOT / 'Core/avs_core/src/gpu_pose_stream716.rs').read_text()

    for token in ('TRNSRTS2', 'INP_SECT', 'TEX_SECT', 'EXT_SECT', 'case 0x06', 'Endian.big', 'final bigRoot', 'preserve the detected order', 'maxDepth', 'maxNodes'):
        assert token in codec, token
    for token in ('formatVersion==2', 'Inp2Codec733.decode', 'Inp2Codec733.encode', 'vendorExtensions'):
        assert token in doc, token
    for token in ('dynamicWeld733', '0x45444d50', '8*1024*1024', 'packetLength711'):
        assert token in affine, token
    for token in ('capacity = 6000', 'if (n > 160)', 'weldTerms733: Float32List.fromList(encoded)'):
        assert token in weld, token
    assert 'terms.length<6000' in welding
    for token in ('b"PMDE"', 'validate_dynamic_weld733', 'dynamic_weld_blocks', 'frame.bytes+=dynamic_weld_bytes', 'PMDE frame data budget'):
        assert token in mesh, token
    for token in ('storage733', 'weld_terms733', 'binding:7', 'WELD_BUDGET733', 'weld_words733'):
        assert token in gpu, token
    assert 'weld_terms733.data[mid].w<id' in shader and 'grid_u.w==13.0' in shader
    assert 'Weak<V>' in cache and 'Arc::as_ptr(extra)' in cache
    assert 'dynamic_weld_slice_tracks_exact_term_count' in pose
    assert "endsWith('.inp2')?'inp2'" in docks and "endsWith('.inp2')?'inp2'" in main and '*.inp2' in picker
    assert (ROOT / 'Flutter/test/inp2_codec733_test.dart').is_file()
    assert (ROOT / 'Flutter/test/puppet_weld_gpu733_test.dart').is_file()
    print('[PASS] INP2 DataNode framing, CRC, texture/vendor preservation reference')
    print('[PASS] PMDE variable-length weld payload, storage binding and cache identity')


if __name__ == '__main__':
    main()
