# Native screen sharing survives isolated playback audio failures
Android MediaProjection and macOS/iOS screen capture use the same bounded
playback packet pump. A failed, malformed or hung playback reply disables that
source's audio without stopping or widening the selected video capture. The
existing independent video watchdog still stops if video itself fails. Audio
uses no alternate microphone, desktop loopback or broader selection.
