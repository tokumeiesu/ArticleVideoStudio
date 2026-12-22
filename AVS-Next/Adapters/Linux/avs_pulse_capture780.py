
"""Record explicitly selected local mix endpoints or verified playback streams."""
import ctypes as C
import os
import re
import sys
import time

V = C.c_void_p
U = C.c_uint32
S = C.c_char_p
I = C.c_int
Z = C.c_size_t
P = C.POINTER
CORE = C.CDLL("libpulse.so.0")
MAX = 128
PCM_WINDOW_BYTES = 23040  # stereo 48kHz PCM16, 120ms

def bind(name, args, result):
    f = getattr(CORE, "pa_" + name)
    f.argtypes, f.restype = args, result
    return f

class Source(C.Structure):
    _fields_ = [("name", S), ("index", U), ("description", S)]

class Spec(C.Structure):
    _fields_ = [("format", I), ("rate", U), ("channels", C.c_uint8)]

# Prefix layouts from the public PulseAudio introspection ABI (PA_CHANNELS_MAX = 32).
class ChannelMap812(C.Structure):
    _fields_ = [("channels", C.c_uint8), ("map", I * 32)]

class Volume812(C.Structure):
    _fields_ = [("channels", C.c_uint8), ("values", U * 32)]

class SinkInput812(C.Structure):
    _fields_ = [("index", U), ("name", S), ("owner", U), ("client", U), ("sink", U),
                ("spec", Spec), ("map", ChannelMap812), ("volume", Volume812),
                ("buffer_usec", C.c_uint64), ("sink_usec", C.c_uint64), ("resample", S),
                ("driver", S), ("mute", I), ("properties", V)]

class Sink812(C.Structure):
    _fields_ = [("name", S), ("index", U), ("description", S), ("spec", Spec),
                ("map", ChannelMap812), ("owner", U), ("volume", Volume812),
                ("mute", I), ("monitor", U), ("monitor_name", S)]

class SourceOut813(C.Structure):
    _fields_ = [("index", U), ("name", S), ("owner", U), ("client", U), ("source", U),
                ("spec", Spec), ("map", ChannelMap812), ("buffer_usec", C.c_uint64),
                ("source_usec", C.c_uint64), ("resample", S), ("driver", S), ("properties", V)]

class Server812(C.Structure):
    _fields_ = [("user", S), ("host", S), ("version", S), ("name", S)]

class Attr(C.Structure):
    _fields_ = [(k, U) for k in ("maxlength", "tlength", "prebuf", "minreq", "fragsize")]

CALLBACK = C.CFUNCTYPE(None, V, P(Source), I, V)
new_loop = bind("mainloop_new", [], V)
get_api = bind("mainloop_get_api", [V], V)
iterate = bind("mainloop_iterate", [V, I, P(I)], I)
prepare_loop = bind("mainloop_prepare", [V, I], I)
poll_loop = bind("mainloop_poll", [V], I)
dispatch_loop = bind("mainloop_dispatch", [V], I)
free_loop = bind("mainloop_free", [V], None)
new_context = bind("context_new", [V, S], V)
connect_context = bind("context_connect", [V, S, I, V], I)
context_state = bind("context_get_state", [V], I)
unref_context = bind("context_unref", [V], None)
disconnect = bind("context_disconnect", [V], None)
get_sources = bind("context_get_source_info_list", [V, CALLBACK, V], V)
cancel_operation = bind("operation_cancel", [V], None)
unref_operation = bind("operation_unref", [V], None)
new_stream = bind("stream_new", [V, S, P(Spec), V], V)
open_stream = bind("stream_connect_record", [V, S, P(Attr), I], I)
stream_state = bind("stream_get_state", [V], I)
device_name = bind("stream_get_device_name", [V], S)
device_index = bind("stream_get_device_index", [V], U)
disconnect_stream = bind("stream_disconnect", [V], I)
unref_stream = bind("stream_unref", [V], None)
peek = bind("stream_peek", [V, P(V), P(Z)], I)
drop = bind("stream_drop", [V], I)

SOURCE_OUT_CB813 = C.CFUNCTYPE(None, V, P(SourceOut813), I, V)
source_out813 = bind("context_get_source_output_info", [V, U, SOURCE_OUT_CB813, V], V)
record_index813 = bind("stream_get_index", [V], U)

SINK_INPUT_CB812 = C.CFUNCTYPE(None, V, P(SinkInput812), I, V)
SINK_CB812 = C.CFUNCTYPE(None, V, P(Sink812), I, V)
SERVER_CB812 = C.CFUNCTYPE(None, V, P(Server812), V)
sink_inputs812 = bind("context_get_sink_input_info_list", [V, SINK_INPUT_CB812, V], V)
sink_info812 = bind("context_get_sink_info_by_index", [V, U, SINK_CB812, V], V)
server_info812 = bind("context_get_server_info", [V, SERVER_CB812, V], V)
is_local812 = bind("context_is_local", [V], I)
prop812 = bind("proplist_gets", [V, S], S)
set_monitor812 = bind("stream_set_monitor_stream", [V, U], I)
get_monitor812 = bind("stream_get_monitor_stream", [V], U)

def wait_op812(loop, op, ready):
    if not op:
        raise RuntimeError("PulseAudio query unavailable")
    try:
        wait(loop, ready, 2)
    finally:
        cancel_operation(op)
        unref_operation(op)

def process_server813(loop, context):
    names = []
    @SERVER_CB812
    def info(_, server, __):
        names.append(server.contents.name if server else None)
    if is_local812(context) != 1:
        raise RuntimeError("local PulseAudio required")
    wait_op812(loop, server_info812(context, info, None), lambda: bool(names))
    if names == [b"pulseaudio"]:
        return "pulse"
    if len(names) == 1 and names[0] and re.fullmatch(rb"PulseAudio \(on PipeWire [0-9][A-Za-z0-9.+~-]{1,47}\)", names[0]):
        return "pipewire"
    raise RuntimeError("local per-stream audio monitor unavailable")

def pipewire_route813(expected_index, target_index, actual_index, source_index, driver, target, reconnect):
    return (expected_index != 0xffffffff and target_index != 0xffffffff and
            actual_index == expected_index and source_index == 0xffffffff and driver == b"PipeWire" and
            target == str(target_index).encode("ascii") and reconnect == b"true")

def verify_pipewire_route813(loop, context, stream, target):
    index = record_index813(stream)
    finished, receipts = 0, []
    if index == 0xffffffff:
        raise RuntimeError("PipeWire record stream has no identity")
    @SOURCE_OUT_CB813
    def info(_, entry, eol, __):
        nonlocal finished
        if eol:
            finished = eol
        elif entry and len(receipts) < 2:
            s = entry.contents
            receipts.append(pipewire_route813(index, target, s.index, s.source, s.driver,
                prop812(s.properties, b"target.object") if s.properties else None,
                prop812(s.properties, b"node.dont-reconnect") if s.properties else None))
    wait_op812(loop, source_out813(context, index, info, None), lambda: finished != 0)
    if finished != 1 or receipts != [True]:
        raise RuntimeError("PipeWire did not confirm a direct, non-reconnecting playback route")


def process_identity812(pid):
    if pid < 1 or pid > 0x7fffffff or pid == os.getpid():
        raise RuntimeError("invalid selected PID")
    path = f"/proc/{pid}"
    if os.stat(path).st_uid != os.geteuid():
        raise RuntimeError("selected PID does not belong to this user")
    # /proc stat permits spaces and parentheses in comm; field 22 is starttime.
    with open(path + "/stat", "rb") as f:
        values = f.read(8192).rsplit(b")", 1)[1].split()
    return int(values[19])

def matches812(loop, context, pid):
    found, finished = [], 0
    pid_bytes = str(pid).encode("ascii")
    @SINK_INPUT_CB812
    def info(_, entry, eol, __):
        nonlocal finished
        if eol:
            finished = eol
        elif entry and len(found) < 2:
            s = entry.contents
            if s.client != 0xffffffff and s.properties and prop812(s.properties, b"application.process.id") == pid_bytes:
                found.append((s.index, s.client, s.sink))
    wait_op812(loop, sink_inputs812(context, info, None), lambda: finished != 0)
    if finished != 1:
        raise RuntimeError("playback stream lookup failed")
    return found

def sink_monitor812(loop, context, sink):
    found, finished = [], 0
    @SINK_CB812
    def info(_, entry, eol, __):
        nonlocal finished
        if eol:
            finished = eol
        elif entry:
            s = entry.contents
            if s.monitor != 0xffffffff and s.monitor_name and valid(s.monitor_name):
                found.append((s.monitor_name, s.monitor))
    wait_op812(loop, sink_info812(context, sink, info, None), lambda: finished != 0)
    if finished != 1 or len(found) != 1:
        raise RuntimeError("selected playback has no monitor")
    return found[0]

def wait_playback814(loop, context, pid, identity, *, identity_of=process_identity812,
                     streams_of=matches812, pause=time.sleep):
    # The source can outlive initial silence. Never attach to a changed PID
    # or fall back to the default monitor while awaiting the selected app.
    while True:
        if identity_of(pid) != identity:
            raise RuntimeError("selected application changed while waiting for playback")
        streams = streams_of(loop, context, pid)
        if len(streams) > 1:
            raise RuntimeError("selected application needs exactly one playback stream")
        if streams:
            if identity_of(pid) != identity:
                raise RuntimeError("selected application changed before playback attached")
            return streams[0]
        pause(0.4)


def may_resume815(loop, context, pid, identity, previous, *, identity_of=process_identity812, streams_of=matches812):
    if identity_of(pid) != identity:
        return False
    now = streams_of(loop, context, pid)
    # A retarget on the same stream ID is not a freshly created stream.
    # Two streams are still ambiguous, even if both claim the same PID.
    return identity_of(pid) == identity and (not now or len(now) == 1 and now[0][0] != previous[0])

class PlaybackEpoch815:
    """Emit only complete 20ms frames; never carry a tail into another route."""
    def __init__(self):
        self.tail = b""

    def feed(self, payload):
        data = self.tail + payload
        framed = (len(data) // 3840) * 3840
        self.tail = data[framed:]
        return data[:framed]


def verify_target812(loop, context, pid, identity, selected):
    if process_identity812(pid) != identity or matches812(loop, context, pid) != [selected]:
        raise RuntimeError("selected playback changed or ended")


def valid(name):
    return name not in (b"default", b"@DEFAULT_SOURCE@") and re.fullmatch(rb"[A-Za-z0-9_.-]{1,512}", name) is not None

def wait(loop, ready, timeout):
    deadline = time.monotonic() + timeout
    while not ready():
        if time.monotonic() >= deadline or iterate(loop, 0, None) < 0:
            raise RuntimeError("PulseAudio timeout")
        time.sleep(.005)

def list_sources(loop, context):
    sources = {}
    finished = 0

    @CALLBACK
    def received(_context, info, eol, _userdata):
        nonlocal finished
        if eol:
            finished = eol
        elif info and len(sources) < MAX:
            entry = info.contents
            if entry.name and valid(entry.name):
                sources[entry.name] = entry.index

    op = get_sources(context, received, None)
    if not op:
        raise RuntimeError("PulseAudio source list unavailable")
    try:
        wait(loop, lambda: finished != 0, 2)
        if finished != 1:
            raise RuntimeError("PulseAudio source list failed")
        return sources
    finally:
        cancel_operation(op)
        unref_operation(op)

def bounded_pcm(ptr, n):
    if n < 0 or n % 4:
        raise RuntimeError("PulseAudio packet alignment")
    keep = min(n, PCM_WINDOW_BYTES)
    if not keep:
        return b""
    # On a burst, keep the newest complete samples. Never allocate the
    # complete server fragment, including PulseAudio's null-pointer holes.
    return C.string_at(ptr.value + n - keep, keep) if ptr else bytes(keep)

def record(loop, context, endpoint, expected_index, process=None, server="pulse"):
    def selected():
        return device_name(stream) == endpoint and device_index(stream) == expected_index
    # PA_SAMPLE_S16LE=3; use the established 48kHz stereo s16le pipe.
    stream = new_stream(context, b"AVS Live Capture", C.byref(Spec(3, 48000, 2)), None)
    if not stream:
        raise RuntimeError("PulseAudio stream unavailable")
    try:
        any_default = 0xffffffff
        attrs = Attr(PCM_WINDOW_BYTES, any_default, any_default, any_default, 3840)
        # PA_STREAM_DONT_MOVE: never migrate from an unplugged selected device.
        if process and set_monitor812(stream, process[2][0]) < 0:
            raise RuntimeError("selected playback stream could not be bound")
        if open_stream(stream, endpoint, C.byref(attrs), 0x0200) < 0:
            raise RuntimeError("PulseAudio record unavailable")
        wait(loop, lambda: stream_state(stream) >= 2, 2)
        if stream_state(stream) != 2 or not selected():
            raise RuntimeError("PulseAudio source changed")
        if process:
            verify_target812(loop, context, *process)
            if get_monitor812(stream) != process[2][0]:
                raise RuntimeError("selected playback stream not bound")
            if server == "pipewire":
                verify_pipewire_route813(loop, context, stream, process[2][0])
            print("AVS_LOOPBACK_READY", file=sys.stderr, flush=True)
        recheck = 0
        epoch = PlaybackEpoch815() if process else None
        while context_state(context) == 4 and stream_state(stream) == 2:
            # Some PipeWire versions keep an idle stream after removing its source.
            # Verify the named source exists even if no stream event is delivered.
            now = time.monotonic()
            if now >= recheck:
                if list_sources(loop, context).get(endpoint) != expected_index:
                    raise RuntimeError("selected PulseAudio endpoint removed")
                if process:
                    verify_target812(loop, context, *process)
                    if server == "pipewire":
                        verify_pipewire_route813(loop, context, stream, process[2][0])
                recheck = now + (0.3 if process else 1)
            if (prepare_loop(loop, 200) < 0 or poll_loop(loop) < 0 or
                    dispatch_loop(loop) < 0 or stream_state(stream) != 2 or not selected()):
                raise RuntimeError("PulseAudio stream ended")
            while True:
                ptr, length = V(), Z()
                if peek(stream, C.byref(ptr), C.byref(length)) < 0:
                    raise RuntimeError("PulseAudio peek failed")
                n = length.value
                if not n:
                    break
                payload = bounded_pcm(ptr, n)
                if drop(stream) < 0:
                    raise RuntimeError("PulseAudio drop failed")
                data = epoch.feed(payload) if epoch else payload
                if data:
                    sys.stdout.buffer.write(data)
                    sys.stdout.buffer.flush()
        raise RuntimeError("PulseAudio stream ended")
    finally:
        disconnect_stream(stream)
        unref_stream(stream)

def main(args):
    app = len(args) == 2 and args[0] == "--record-process" and re.fullmatch(r"[1-9][0-9]{0,9}", args[1])
    if args not in (["--list"], ["--process-support"]) and not app and not (len(args) == 2 and args[0] == "--record" and valid(os.fsencode(args[1]))):
        raise ValueError("explicit source required")
    loop = new_loop()
    if not loop:
        raise RuntimeError("PulseAudio loop unavailable")
    context = None
    try:
        context = new_context(get_api(loop), b"AVS")
        # PA_CONTEXT_NOAUTOSPAWN: never start a system audio service.
        if not context or connect_context(context, None, 1, None) < 0:
            raise RuntimeError("PulseAudio connection unavailable")
        wait(loop, lambda: context_state(context) >= 4, 2)
        if context_state(context) != 4:
            raise RuntimeError("PulseAudio connection failed")
        if app or args == ["--process-support"]:
            server = process_server813(loop, context)
            if not app:
                print("AVS_PULSE_PROCESS_812")
                return
            pid = int(args[1])
            identity = process_identity812(pid)
            while True:
                print("AVS_LOOPBACK_WAITING", file=sys.stderr, flush=True)
                target = wait_playback814(loop, context, pid, identity)
                try:
                    endpoint, index = sink_monitor812(loop, context, target[2])
                    if list_sources(loop, context).get(endpoint) != index:
                        raise RuntimeError("selected playback monitor unavailable")
                    record(loop, context, endpoint, index, (pid, identity, target), server=server)
                except RuntimeError:
                    # A route failure by itself cannot justify a new capture.
                    # Only retirement of the original stream of the same live
                    # app can, and the new route must pass full validation.
                    if context_state(context) != 4 or not may_resume815(loop, context, pid, identity, target):
                        raise
                    time.sleep(0.15)
                else:
                    return
        sources = list_sources(loop, context)
        if args == ["--list"]:
            for endpoint, index in sources.items():
                print(index, endpoint.decode("ascii"), sep="\t")
        else:
            endpoint = os.fsencode(args[1])
            if endpoint not in sources:
                raise RuntimeError("selected PulseAudio endpoint unavailable")
            record(loop, context, endpoint, sources[endpoint])
    finally:
        if context:
            disconnect(context)
            unref_context(context)
        free_loop(loop)

if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except BrokenPipeError:
        sys.exit(0)
    except (OSError, RuntimeError, ValueError) as exc:
        print(exc, file=sys.stderr)
        sys.exit(2)

