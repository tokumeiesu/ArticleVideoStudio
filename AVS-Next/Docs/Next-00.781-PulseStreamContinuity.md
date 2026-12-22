# Pulse playback continuity after a burst
Linux desktop receives at most the newest 120 ms from a large Pulse protocol
fragment instead of stopping the selected audio stream. PCM remains strictly
frame aligned and holes become bounded silence. The stream is pinned to the
server's name and index; losing the selected source does not retarget capture.
This does not change the Wayland portal, Windows, Android or Apple adapters.
