# 00.841: JIZURA and PlayView transport
Play and Space use the same project transport after the PlayView canvas or its Play button is clicked. The editor and accessible UI controls retain their text/key handling. Space repeat cannot repeatedly toggle playback. While playing, Stop is not blocked by unrelated background preparation.
At the exact end of the timeline, the monitor samples the final in-range tick while the recorded playhead time and export interval remain unchanged. This does not suppress intentional fades in the source or render visual frames beyond the end.
JIZURA indexed motion uses the regular GPU compositor and RGBA readback for presentation, instead of depending on the platform shared-texture presentation path. Only JIZURA indexed video is routed this way; existing other GPU use and native export remain unchanged.
If playback interrupts a pending JIZURA render, the edit is queued for synchronization after Stop instead of committing during playback or being lost.

