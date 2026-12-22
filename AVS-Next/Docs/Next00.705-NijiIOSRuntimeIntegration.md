# Next 00.705 — Niji iOS Runtime Integration

Optional iPhoneOS ARM64 build-time plugin, not enabled in the default IPA until
Apple build/signing and device verification are available. On a Mac builder,
`AVS_NEXT_NIJI_IOS705=1` opts in; the normal iOS adapter stages the plugin, pins
MediaPipeTasksVision and MediaPipeTasksCommon to 0.10.21, adds camera purpose
text, defines AVS_NIJI_IOS705 in the Flutter release, verifies the resolved
Podfile.lock, and copies the SHA-256 checked existing face model before signing.
No on-device native-code download. Windows/Linux/macOS/Android unchanged.

AVFoundation camera (built-in wide-angle cameras), serial VIDEO inference,
permission and generation guard, latest-frame transport, background/interruption
stop, fixed portrait capture, Flip when supported, RGBA/Wire layers and shared
V/W/T/B controls, existing mobile channel and Binding. Swift pose math and wire
connections follow the bundled nijitrack source. Capture/inference SDK is CPU;
no GPU/NPU claim. The existing shared Flutter lifecycle also remains in force.

Verified: Swift math and C++ upstream compiled on Linux, 128 landmark sets / 1280
values, maximum difference 1.13e-7; preview composition and point drawing;
actual Python staging/attach with fixture bundle and lock, rejection of changed
version and corrupted model; all 2626 edge pairs; limited Dart static gate.
Swift Apple plugin syntax parsed, but no Apple SDK typecheck, actual CocoaPods
resolution, Xcode compile/link, IPA signing, real inference, camera or Flutter
runtime test. Capture orientation fixed to portrait; external cameras and GPU/NPU
not implemented. The opt-in is not wired to Manager GUI and may not be forwarded
by the Windows/WSL Apple route. No changes to default iOS runner or GUI.
