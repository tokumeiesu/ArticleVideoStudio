# OpenUtau note expression on mobile
The same DAW pitch editor now sends per-note pitch points and vibrato to the Android and iOS OpenUtau adapter. Rest positions and unedited notes are unchanged. The ABI rejects malformed, unordered and excessive points before generating the private USTX. The renderer is classic CPU Worldline, not an NPU or AI claim. The new host must be rebuilt for Android/iOS; older installed native hosts remain usable for unedited notes.

QA uses the official Teto Classic UTAU bank in an isolated profile; neither the bank nor rendered WAV is shipped. The mobile managed code can be exercised on Linux with the same OpenUtau Core, but this does not test Android/iOS packaging or physical hardware.
