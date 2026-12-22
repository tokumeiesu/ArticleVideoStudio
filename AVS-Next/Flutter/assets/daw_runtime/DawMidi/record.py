"""Ports of StudioMidiStream375 and Windows/Linux DawMidi367. Stdlib only."""
import argparse
import ctypes as C
import glob
import json
import os
import queue
import struct
import sys
import threading
import time


class MidiStream:
    def __init__(self, note):
        self.note = note
        self.status = self.needed = self.count = self.first = 0
        self.sysex = False

    def feed(self, data):
        for b in data:
            if b >= 0xf8:
                continue
            if b >= 0x80:
                self.count = 0
                self.sysex = b == 0xf0
                self.status = b if b < 0xf0 else 0
                self.needed = (1 if self.status & 0xe0 == 0xc0 else 2) if self.status else 0
                continue
            if self.sysex or not self.status:
                continue
            if not self.count:
                self.first = b
            self.count += 1
            if self.count < self.needed:
                continue
            self.count = 0
            kind = self.status & 0xf0
            if kind in (0x80, 0x90):
                self.note(self.status & 15, self.first, b if kind == 0x90 else 0)


def vlq(n):
    if not 0 <= n <= 0xfffffff:
        raise ValueError('MIDI time range')
    result = [n & 127]
    n >>= 7
    while n:
        result.append(128 | (n & 127))
        n >>= 7
    return bytes(reversed(result))


class Take:
    def __init__(self, bpm):
        if not 20 <= bpm <= 300:
            raise ValueError('BPM range')
        self.us = round(60_000_000 / bpm)
        self.active = {}
        self.notes = []
        self.count = 0

    def tick(self, elapsed_ns):
        return max(0, round(min(elapsed_ns, 120_000_000_000) * 480 / (self.us * 1000)))

    def note(self, ch, key, vel, ns):
        if not (0 <= ch < 16 and 0 <= key < 128 and 0 <= vel < 128):
            raise ValueError('invalid MIDI event')
        t = self.tick(ns)
        k = ch, key
        if k in self.active:
            start, v = self.active.pop(k)
            t = max(start + 1, t)
            self.notes.append((start, t, ch, key, v))
        if vel:
            self.count += 1
            if self.count > 4096:
                raise ValueError('MIDI note limit (4096)')
            self.active[k] = t, vel

    def finish(self, ns):
        t = self.tick(ns)
        for ch, key in list(self.active):
            self.note(ch, key, 0, ns)
        if not self.notes:
            raise ValueError('no MIDI notes recorded')
        events = [(0, 0, b'\xff\x51\x03' + self.us.to_bytes(3, 'big'))]
        for a, z, ch, key, vel in self.notes:
            events.extend([(a, 2, bytes([0x90 | ch, key, vel])), (z, 1, bytes([0x80 | ch, key, 0]))])
        body = bytearray()
        last = 0
        for at, _, data in sorted(events):
            body += vlq(at - last) + data
            last = at
        body += vlq(max(t, last) - last) + b'\xff\x2f\x00'
        return b'MThd' + struct.pack('>IHHH', 6, 0, 1, 480) + b'MTrk' + struct.pack('>I', len(body)) + body


class WinCaps(C.Structure):
    _fields_ = [('manufacturer', C.c_ushort), ('product', C.c_ushort), ('version', C.c_uint32), ('name', C.c_wchar * 32), ('support', C.c_uint32)]


def winmm():
    w = C.WinDLL('winmm.dll')
    w.midiInGetNumDevs.restype = C.c_uint
    w.midiInGetDevCapsW.argtypes = [C.c_size_t, C.POINTER(WinCaps), C.c_uint]
    cb = C.WINFUNCTYPE(None, C.c_void_p, C.c_uint, C.c_size_t, C.c_size_t, C.c_size_t)
    w.midiInOpen.argtypes = [C.POINTER(C.c_void_p), C.c_uint, cb, C.c_size_t, C.c_uint]
    for name in ('midiInStart', 'midiInStop', 'midiInReset', 'midiInClose'):
        getattr(w, name).argtypes = [C.c_void_p]
    return w, cb


def devices():
    if sys.platform == 'win32':
        w, _ = winmm()
        result = []
        for i in range(w.midiInGetNumDevs()):
            cap = WinCaps()
            if w.midiInGetDevCapsW(i, C.byref(cap), C.sizeof(cap)) == 0:
                result.append({'id': str(i), 'name': cap.name})
        return result
    if sys.platform.startswith('linux'):
        return [{'id': p, 'name': os.path.basename(p)} for p in sorted(glob.glob('/dev/snd/midiC*D*'))]
    raise RuntimeError('MIDI adapter not implemented on this OS')


class LinuxInput:
    def __init__(self, device, event):
        self.fd = os.open(device, os.O_RDONLY | os.O_NONBLOCK)
        self.parser = MidiStream(event)

    def poll(self):
        for _ in range(16):
            try:
                data = os.read(self.fd, 256)
            except BlockingIOError:
                return
            except InterruptedError:
                continue
            if not data:
                return
            self.parser.feed(data)

    def close(self):
        os.close(self.fd)


class WindowsInput:
    def __init__(self, device, event):
        self.w, cb = winmm()
        self.handle = C.c_void_p()
        self.pending = queue.Queue(maxsize=16384)
        self.overflow = False
        self.event = event
        @cb
        def callback(handle, msg, instance, data, stamp):
            if msg == 0x3c3:
                status = data & 255
                kind = status & 240
                if kind in (0x80, 0x90):
                    try:
                        self.pending.put_nowait((status & 15, (data >> 8) & 127, (data >> 16) & 127 if kind == 0x90 else 0, time.monotonic_ns()))
                    except queue.Full:
                        self.overflow = True
        self.callback = callback
        if self.w.midiInOpen(C.byref(self.handle), int(device), callback, 0, 0x30000):
            raise OSError('midiInOpen failed')
        if self.w.midiInStart(self.handle):
            self.close()
            raise OSError('midiInStart failed')

    def poll(self):
        if self.overflow:
            raise RuntimeError('MIDI input overflow')
        for _ in range(16384):
            try:
                ch, key, vel, stamp = self.pending.get_nowait()
            except queue.Empty:
                return
            self.event(ch, key, vel, stamp)

    def close(self):
        self.w.midiInStop(self.handle)
        self.w.midiInReset(self.handle)
        self.w.midiInClose(self.handle)


def record(device, bpm, path, monitor=False):
    if device not in {d['id'] for d in devices()}:
        raise ValueError('MIDI device not found')
    take = Take(bpm)
    command = queue.Queue(maxsize=1)
    def read_stop():
        data = bytearray()
        while len(data) < 32 and b'\n' not in data:
            part = os.read(0, 32 - len(data))
            if not part:
                break
            data.extend(part)
        command.put(bytes(data).strip().decode('ascii', errors='replace'))  # EOF = cancel
    threading.Thread(target=read_stop, daemon=True).start()
    start = time.monotonic_ns()
    pending = []
    def event(ch, key, vel, stamp=None):
        relevant = bool(vel) or (ch, key) in take.active
        take.note(ch, key, vel, max(0, (time.monotonic_ns() if stamp is None else stamp) - start))
        if monitor and relevant:
            pending.append([ch, key, vel])
    source = (WindowsInput if sys.platform == 'win32' else LinuxInput)(device, event)
    try:
        print(json.dumps({'ready': True, 'elapsed_us': min(120_000_000, (time.monotonic_ns() - start) // 1000)}), flush=True)
        while True:
            source.poll()
            if pending:
                print(json.dumps({'monitor': pending}), flush=True)
                pending.clear()
            elapsed = time.monotonic_ns() - start
            try:
                cmd = command.get_nowait()
            except queue.Empty:
                cmd = 'stop' if elapsed >= 120_000_000_000 else None
            if cmd is not None:
                if cmd != 'stop':
                    return
                break
            time.sleep(.002)
        data = take.finish(elapsed)
        with open(path, 'xb') as f:
            f.write(data)
            f.flush()
            os.fsync(f.fileno())
        print(json.dumps({'notes': len(take.notes)}), flush=True)
    finally:
        source.close()


def main():
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest='op', required=True)
    sub.add_parser('list')
    r = sub.add_parser('record')
    r.add_argument('device'); r.add_argument('bpm', type=float); r.add_argument('path'); r.add_argument('--monitor', action='store_true')
    a = p.parse_args()
    if a.op == 'list':
        print(json.dumps(devices(), ensure_ascii=True))
    else:
        record(a.device, a.bpm, a.path, a.monitor)


if __name__ == '__main__':
    main()
