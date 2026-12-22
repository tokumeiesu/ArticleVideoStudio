"""Use the desktop portal to pipe the selected Wayland source as RGBA frames."""

import os
import sys
import uuid
import signal
import time

try:
    import gi

    from gi.repository import Gio, GLib
except (ImportError, ValueError):
    print("AVS_PORTAL_DEPS", file=sys.stderr, flush=True)
    sys.exit(2)

BUS = "org.freedesktop.portal.Desktop"
DESKTOP = "/org/freedesktop/portal/desktop"
SCREENCAST = "org.freedesktop.portal.ScreenCast"
REQUEST = "org.freedesktop.portal.Request"
SESSION = "org.freedesktop.portal.Session"


class CaptureFailure(Exception):
    pass


def close_object(connection, path, interface):
    if path:
        try:
            connection.call_sync(BUS, path, interface, "Close", None, None,
                                 Gio.DBusCallFlags.NONE, 1000, None)
        except GLib.Error:
            pass


def portal_property(connection, name):
    return connection.call_sync(
        BUS, DESKTOP, "org.freedesktop.DBus.Properties", "Get",
        GLib.Variant("(ss)", (SCREENCAST, name)), GLib.VariantType("(v)"),
        Gio.DBusCallFlags.NONE, 4000, None).unpack()[0]


def portal_request(connection, method, signature, params, options, timeout):
    loop = GLib.MainLoop()
    token = "avs_" + uuid.uuid4().hex
    sender = connection.get_unique_name()[1:].replace(".", "_")
    handle = f"{DESKTOP}/request/{sender}/{token}"
    response = None
    clock = 0

    def receive(_conn, _sender, path, _interface, _signal, values):
        nonlocal response
        if path == handle and values.get_type_string() == "(ua{sv})":
            response = values.unpack()
            loop.quit()

    def expired():
        nonlocal clock
        clock = 0
        loop.quit()
        return GLib.SOURCE_REMOVE

    # Subscribe before calling the method so an immediate Response cannot be missed.
    subscription = connection.signal_subscribe(BUS, REQUEST, "Response", None, None,
                                               Gio.DBusSignalFlags.NONE, receive)
    try:
        options["handle_token"] = GLib.Variant("s", token)
        handle = connection.call_sync(
            BUS, DESKTOP, SCREENCAST, method, GLib.Variant(signature, (*params, options)),
            GLib.VariantType("(o)"), Gio.DBusCallFlags.NONE, 5000, None).unpack()[0]
        clock = GLib.timeout_add_seconds(timeout, expired)
        loop.run()
        if response is None:
            raise CaptureFailure("AVS_PORTAL_REQUEST_TIMEOUT")
        if response[0] == 1:
            raise CaptureFailure("AVS_PORTAL_CANCELLED")
        if response[0] != 0:
            raise CaptureFailure("AVS_PORTAL_UNAVAILABLE")
        return response[1]
    finally:
        if clock:
            GLib.source_remove(clock)
        connection.signal_unsubscribe(subscription)
        if response is None:
            close_object(connection, handle, REQUEST)


def write_frame(sample, width, height):
    buffer = sample.get_buffer()
    layout = GstVideo.buffer_get_video_meta(buffer)
    if layout is None:
        layout = GstVideo.VideoInfo.new_from_caps(sample.get_caps())
    offset, stride, row_bytes = layout.offset[0], layout.stride[0], width * 4
    success, mapped = buffer.map(Gst.MapFlags.READ)
    if not success:
        raise CaptureFailure("AVS_PORTAL_STREAM_ERROR")
    try:
        data = memoryview(mapped.data)
        if stride < row_bytes or offset + (height - 1) * stride + row_bytes > len(data):
            raise CaptureFailure("AVS_PORTAL_STREAM_ERROR")
        if stride == row_bytes:
            sys.stdout.buffer.write(data[offset:offset + row_bytes * height])
        else:
            for row in range(height):
                start = offset + row * stride
                sys.stdout.buffer.write(data[start:start + row_bytes])
        sys.stdout.buffer.flush()
    finally:
        buffer.unmap(mapped)


def pin_source791(source, fd, fps, node, serial):
    # WirePlumber must never replace the explicitly shared portal node.
    # A portal remote is already scoped; this also disables policy fallback
    # and later target relocation inside that remote.
    source.set_property("fd", fd)
    source.set_property("keepalive-time", max(1, 1000 // fps))
    source.set_property("resend-last", False)
    if source.find_property("dont-reconnect"):
        source.set_property("dont-reconnect", True)
    if source.find_property("stream-properties"):
        source.set_property("stream-properties", Gst.Structure.new_from_string(
            "props, node.dont-fallback=(string)true, node.dont-move=(string)true, "
            "node.dont-reconnect=(string)true"))
    if serial is not None:
        if type(serial) is not int or serial <= 0 or not source.find_property("target-object"):
            raise CaptureFailure("AVS_PORTAL_TARGET_UNSUPPORTED")
        source.set_property("target-object", str(serial))
    else:
        if type(node) is not int or not (0 < node < 0xffffffff):
            raise CaptureFailure("AVS_PORTAL_STREAM_ERROR")
        source.set_property("path", str(node))


def pipe_frames(connection, session, width, height, fps, node, serial):
    pipeline = None
    fd = None
    closed = False

    def session_closed(*_args):
        nonlocal closed
        closed = True

    # A closed session can race with the synchronous fd reply.
    subscription = connection.signal_subscribe(BUS, SESSION, "Closed", session, None,
                                               Gio.DBusSignalFlags.NONE, session_closed)
    try:
        reply, descriptors = connection.call_with_unix_fd_list_sync(
            BUS, DESKTOP, SCREENCAST, "OpenPipeWireRemote", GLib.Variant("(oa{sv})", (session, {})),
            GLib.VariantType("(h)"), Gio.DBusCallFlags.NONE, 5000, None, None)
        fd = descriptors.get(reply.unpack()[0])
        context = GLib.MainContext.default()
        while context.pending():
            context.iteration(False)
        if closed:
            raise CaptureFailure("AVS_PORTAL_SESSION_CLOSED")
        pipeline = Gst.parse_launch(
            "pipewiresrc name=capture ! queue max-size-buffers=2 leaky=downstream "
            "! videoconvert ! videoscale add-borders=true ! videorate "
            f"! video/x-raw,format=RGBA,width={width},height={height},framerate={fps}/1,pixel-aspect-ratio=1/1 "
            "! appsink name=output max-buffers=2 drop=true sync=true")
        source = pipeline.get_by_name("capture")
        pin_source791(source, fd, fps, node, serial)
        sink = pipeline.get_by_name("output")
        bus = pipeline.get_bus()
        if pipeline.set_state(Gst.State.PLAYING) == Gst.StateChangeReturn.FAILURE:
            raise CaptureFailure("AVS_PORTAL_STREAM_ERROR")
        first_frame_deadline = time.monotonic() + 8.0
        while not closed:
            while context.pending():
                context.iteration(False)
            if closed or bus.pop_filtered(Gst.MessageType.ERROR | Gst.MessageType.EOS) is not None:
                break
            sample = sink.emit("try-pull-sample", 100 * Gst.MSECOND)
            if sample is not None:
                write_frame(sample, width, height)
                first_frame_deadline = None
            elif first_frame_deadline is not None and time.monotonic() >= first_frame_deadline:
                raise CaptureFailure("AVS_PORTAL_FRAME_TIMEOUT")
        raise CaptureFailure("AVS_PORTAL_SESSION_CLOSED" if closed else "AVS_PORTAL_STREAM_ERROR")
    finally:
        connection.signal_unsubscribe(subscription)
        if pipeline is not None:
            pipeline.set_state(Gst.State.NULL)
        if fd is not None:
            os.close(fd)


def stop_requested(*_args):
    raise KeyboardInterrupt

def cursor_modes793(connection):
    try:
        flags = portal_property(connection, "AvailableCursorModes")
        return flags if type(flags) is int and flags >= 0 else 0
    except GLib.Error:
        # Before portal API v2, the implicit default is hidden.
        return 0


def cursor_options793(connection, requested):
    flags = cursor_modes793(connection)
    if requested == "embedded":
        if not flags & 2:
            raise CaptureFailure("AVS_PORTAL_CURSOR_UNAVAILABLE")
        return {"cursor_mode": GLib.Variant("u", 2)}
    if requested != "hidden":
        raise CaptureFailure("AVS_PORTAL_STREAM_ERROR")
    return {"cursor_mode": GLib.Variant("u", 1)} if flags & 1 else {}


def main():
    global Gst, GstVideo
    try:
        gi.require_version("Gst", "1.0")
        gi.require_version("GstVideo", "1.0")
        from gi.repository import Gst, GstVideo
    except (ImportError, ValueError) as error:
        raise CaptureFailure("AVS_PORTAL_DEPS") from error
    signal.signal(signal.SIGTERM, stop_requested)
    probe = sys.argv[1:] == ["--capabilities"]
    args = ["monitor", 16, 16, 1] if probe else sys.argv[1:]
    if len(args) not in (4, 5):
        raise CaptureFailure("AVS_PORTAL_STREAM_ERROR")
    mode, width, height, fps = args[:4]
    cursor = args[4] if len(args) == 5 else "hidden"
    width, height, fps = map(int, (width, height, fps))
    if mode not in ("monitor", "window") or not (16 <= width <= 3840 and 16 <= height <= 2160 and 1 <= fps <= 60):
        raise CaptureFailure("AVS_PORTAL_STREAM_ERROR")

    Gst.init(None)
    for element in ("pipewiresrc", "videoconvert", "videoscale", "videorate", "appsink"):
        if Gst.ElementFactory.find(element) is None:
            raise CaptureFailure("AVS_PORTAL_DEPS")

    connection = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    types = portal_property(connection, "AvailableSourceTypes")
    if type(types) is not int or types < 0:
        raise CaptureFailure("AVS_PORTAL_UNAVAILABLE")
    if probe:
        # Read-only: no capture session, permission prompt, or PipeWire fd.
        print(f"AVS_WAYLAND_SCOPES {types & 3} CURSOR {cursor_modes793(connection) & 2}", flush=True)
        return
    source_type = 1 if mode == "monitor" else 2
    if not types & source_type:
        raise CaptureFailure("AVS_PORTAL_WINDOW_UNAVAILABLE" if mode == "window" else "AVS_PORTAL_UNAVAILABLE")

    cursor_options = cursor_options793(connection, cursor)
    session = None
    try:
        session = portal_request(connection, "CreateSession", "(a{sv})", (),
                                 {"session_handle_token": GLib.Variant("s", "avs_" + uuid.uuid4().hex)}, 5)["session_handle"]
        portal_request(connection, "SelectSources", "(oa{sv})", (session,),
                       {"types": GLib.Variant("u", source_type), "multiple": GLib.Variant("b", False), **cursor_options}, 5)
        streams = portal_request(connection, "Start", "(osa{sv})", (session, ""), {}, 120)["streams"]
        if len(streams) != 1:
            raise CaptureFailure("AVS_PORTAL_STREAM_ERROR")
        node, properties = streams[0]
        if properties.get("source_type", source_type) != source_type:
            raise CaptureFailure("AVS_PORTAL_STREAM_ERROR")
        try:
            pipe_frames(connection, session, width, height, fps, node, properties.get("pipewire-serial"))
        except GLib.Error as error:
            raise CaptureFailure("AVS_PORTAL_STREAM_ERROR") from error
    finally:
        close_object(connection, session, SESSION)


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        sys.exit(0)
    except CaptureFailure as error:
        print(error, file=sys.stderr, flush=True)
        sys.exit(2)
    except GLib.Error:
        print("AVS_PORTAL_UNAVAILABLE", file=sys.stderr, flush=True)
        sys.exit(2)
