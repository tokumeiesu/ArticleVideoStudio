# Linux desktop playback/device audio without pactl or FFmpeg
The packaged Linux adapter opens the selected PulseAudio or PipeWire-Pulse
source through libpulse. It emits the same PCM16 stereo 48kHz pipe contract,
does not start a daemon and cannot move to a different source when unplugged.
Wayland permission and video sourcing continue to use the system portal.
Legacy unpackaged development runs retain the prior command-line route.
