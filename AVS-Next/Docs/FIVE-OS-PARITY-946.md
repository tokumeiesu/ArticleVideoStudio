# AVS Next 00.946: Five-platform feature audit

This records source routes, not proof that all device/codec/model combinations work. For exporting an actual video the encoder must be present; for AI/speech/singing licensed models must be present and the matching runtime must actually load.

| Platform | AI | Video export & save | 3D | Application capture | TTS | Kasane Teto / OpenUtau | Instruments |
|---|---|---|---|---|---|---|---|
| Windows | Local llama/GGUF with compatible runtime, optional workflow packages | FFmpeg H.264/HEVC when available, Rust AVI/PNG, Save As | Shared Flutter/Rust edit and D3D11 presentation route | User-selected WGC/FFmpeg/Windows window helper | Managed VOICEVOX/Aivis runtime & models | Managed voice model and signed/compatible OpenUtau backend | Shared timeline MIDI/PCM and available audio device |
| Linux | Local llama/GGUF with compatible desktop runtime, optional workflow packages | FFmpeg H.264/HEVC when available, Rust AVI/PNG, Save As | Shared edited scene; rendering backend depends on driver | Wayland portal/PipeWire or X11 with appropriate source/FFmpeg | Managed or compatible runtime & models | Managed voice model and compatible OpenUtau backend | Shared timeline MIDI/PCM and available audio device |
| macOS | Compatible llama and optional workflow runtime/dependencies | Apple native MP4 or FFmpeg where supported, Rust AVI/PNG, Save As | Shared edited scene; Metal presentation route | User-approved ScreenCaptureKit on supported macOS and permissions | Managed VOICEVOX/Aivis framework and models | Compatible renderer and separately supplied permitted bank | Shared timeline MIDI/PCM; do not infer parity with legacy MIDI worker |
| Android | Bundled ARM64 llama; compatible model and staged Vulkan/approved workflow dependencies | MediaCodec MP4; Rust AVI/PNG; SAF Create Document | Shared edited scene, supported Android presentation/driver | MediaProjection permission; app sharing when Android offers it | Packaged native runtime, dictionary and model | Native OpenUtau support is build-dependent; voice bank required | Shared timeline MIDI/PCM and available audio device |
| iOS | Bundled ARM64 llama and compatible GGUF; Metal generation with bundle/models; unrestricted ComfyUI/fixed Python extension parity absent | AVFoundation MP4, Rust AVI/PNG; Files export copy | Shared edited scene; Metal presentation route | ReplayKit app self capture or supported system-picker path; arbitrary other-app selection not implemented | App-signed speech backend, dictionary and models | Native OpenUtau support is build-dependent; voice bank required | Shared timeline MIDI/PCM and available audio device |

## Change

Once a movie and optional subtitle/chapters are published, the export results dialog can copy the individual files out using the system save UI. For a digest only the published Bundle, never the encoder working directory, is offered. Original media stays in AVS; cancelled pickers do not move it. PNG sequences and standalone audio are unchanged. This does not modify the codec, capture consent, voice bank redistribution, AI model licensing, or project formats.

Source entry points: Flutter/lib/main.dart, media_mp4_export.dart, export_delivery946.dart, platform/capture_adapter.dart, platform/macos_capture_adapter.dart, environment_teto_execution.dart, mobile_openutau312.dart, Adapters/{Android,Apple,Windows,Linux}; per-target build requires platform-provided dependencies.

Platform documentation:
- Android MediaProjection: https://developer.android.com/media/grow/media-projection
- Android Storage Access Framework: https://developer.android.com/training/data-storage/shared/documents-files
- Apple ScreenCaptureKit: https://developer.apple.com/documentation/screencapturekit
- Apple Files export as copy: https://developer.apple.com/documentation/uikit/uidocumentpickerviewcontroller/init(forexporting:ascopy:)

Order of remaining work: tested fallback/packaged codecs, compatible local workflows on Apple mobile, signed speech and singing artifacts and voice-bank availability, on-device Android/iOS and macOS/Linux acceptance, capture restrictions whose UX cannot be made identical. Manager optimization and publication were not included before passing parity. No source has been made public and no store submission was made.
