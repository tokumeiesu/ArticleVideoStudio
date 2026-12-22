# AVS Next 00.756: Linux X11 application window input

The Live workspace offers the same screen/app selection flow on local Linux X11.
Select a named window from the AVS picker. The X11 adapter uses the selected
drawable, not the root desktop, and checks its ID, PID and title again before
starting. If the target disappears or FFmpeg cannot capture that target, AVS
does not switch to the desktop. X11 may stop if the window closes, is minimized
or shrinks; select it again when needed. No recording or publishing starts
automatically. The selected PulseAudio monitor, if any, is not per-app audio.

Requirements: a local X11 desktop using an EWMH window manager, wmctrl, and
FFmpeg with x11grab window_id. Wayland still uses the OS ScreenCast portal;
XWayland is not treated as a full X11 desktop. See [FFmpeg x11grab](https://www.ffmpeg.org/ffmpeg-devices.html#x11grab).
The old Foundation 05.39 adapter provided the strict local-display / window-ID
contract; this Next implementation adds discovery and start-time revalidation.
