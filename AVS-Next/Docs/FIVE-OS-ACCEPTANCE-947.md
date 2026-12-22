# AVS Next 00.947: Five-platform acceptance checklist

This is a procedure for the person operating each device, not a record of tests on their device. Start from an empty test project. Use only supplied public or self-made fixtures and test-window capture. Do not use a personal project or a protected application as a fixture. Test app permission denial before granting it and save the output to a disposable location.

## Same acceptance sequence on Windows, Linux, macOS, Android and iOS

1. **AI editing:** Load a compatible local GGUF. Place two selected synthetic clips in the shared timeline. In the existing AI chat request a trim/reorder. Check the proposed edit and scope; apply, undo and reopen. Check that missing runtime, incompatible GGUF and cancel produce an explicit outcome without changing the timeline. Keep unrestricted AI editing disabled for this test.
2. **Graph:** In the ComfyUI dock connect EmptyImage and SolidMask to JoinImageWithAlpha, then ImageToMask (alpha), CropMask, MaskToImage and PreviewImage. Use a 3x2 RGB image, SolidMask 0.25, CropMask x=1, y=1, 512x512. Expected: a 2x1 grey result #BFBFBF. Try alpha on RGB only and an empty crop: both should reject. This common path requires neither Python nor a GPU model. Try separately a graph with an installed native tensor model; save the exact node/environment diagnostic when unavailable. Do not import or run unknown executable extensions.
3. **Video:** Make a 2-second sequence with a readable timestamp, motion and a non-silent audio clip. Export H.264/AAC at 1280x720/30 fps and HEVC separately where listed, then AVI. Copy into the OS-selected location. Re-open, check duration, video plays to last frame, and verify real audio. Cancel once midway and ensure no corrupt destination is offered. 00.947 adds top-level MP4 box bounds and non-empty sample payload checks before publication; this does not prove decodability of every stream.
4. **3D:** In the same project add a cube and a plane, push/pull, orbit through vertical, switch shading, change the 3D cursor and undo. Check geometry and orientation after save/reopen; export a sequence. Record whether the hardware adapter or its fallback ran; never assume acceleration from the rendered image alone.
5. **Capture:** Use a test window with moving colored rectangles. First cancel OS permission, then choose the supported scope from the OS picker and confirm changing frames and a clean stop. On Linux separately note Wayland portal vs X11. Android uses MediaProjection; only check single app if the system offers it. macOS 14+ uses ScreenCaptureKit with consent. iOS uses self-app ReplayKit, or its system picker in matching iOS 27+ builds; arbitrary other-app target selection is not available. Do not bypass the operating system's permission.
6. **Speech / singing:** Separately verify VOICEVOX, Aivis, Teto spoken voice and Teto/OpenUtau singing. Record real engine name, runtime receipt or ABI, selected licensed voice and WAV content. Run one real model request, one missing-model case and one cancel. A substitute speech synthesizer or a generic OpenUtau bank does not prove Kasane Teto. Runtime bundles must be built, signed where required, and licensed models/banks installed.
7. **Instruments:** Add a two-voice MIDI clip, choose the same built-in sound/installed bank, and render a non-silent PCM WAV. Separately verify listening through the physical output and two simultaneous notes, then reconnect the output device. External desktop plugins/physical MIDI devices require separate platform-specific validation; they are not the built-in instrument route.

## Platform conditions

- Windows/Linux H.264 and HEVC need an installed FFmpeg with the corresponding encoder. macOS uses AVFoundation/VideoToolbox, or FFmpeg when appropriate. Android uses MediaCodec; iOS uses AVFoundation. Native codecs and 8K are hardware/OS-specific, not guaranteed. In particular 8K HEVC is still the desktop FFmpeg route only.
- Portable ComfyUI graph nodes share one bounded, file-free executor. Torch nodes, checkpoint support, GPU APIs, native custom nodes and Python extensions are separate; iOS cannot be treated as unrestricted desktop Python. The changes do not extend the existing user authorization model.
- 00.947 does not claim platform parity for the external engine/plugin/model ecosystem and does not modify Manager scheduling or deploy to stores.

Reference: official ComfyUI mask node definitions at https://github.com/Comfy-Org/ComfyUI/blob/master/comfy_extras/nodes_mask.py .

## 00.948追加確認

- macOSは4K以下の書き出しでFFmpegより先にAVFoundationを使います。PCM音声は映像の範囲で読み出し、AACへエンコード。音声が空、破損、AACへの追加に失敗した場合は成功扱いしません。FFmpeg導入済みならmacOSでネイティブ失敗時の予備経路になります。8K HEVCは従来どおり対応FFmpegが必要。macOS実機では、FFmpegがない状態で短い音声入りH.264とHEVCを個別に書き出し、最後の映像と音声まで再生してください。
- デスクトップの重音テトは、公式音源の導入記録だけでは準備済みにしません。同じベース記録、署名ではなくSHA-256で同一性を確認したバンドルマニフェスト、対応ホスト、音源のcharacter/oto.ini/WAVを照合します。これは起動前確認です。実行時は既存ワーカーが全ファイルを照合します。Windows上の現行OpenUtauフォルダーでは導入記録と実ファイルを確認できなかったため、ユーザーによるOpenUtau・公式音源の導入と音声実機試験が必要です。Android/iOSは署名済み組み込みOpenUtauと公式音源確認が必要で、音源を更新ZIPに再配布していません。規約: https://kasaneteto.jp/guideline/voice.html
- ComfyUIの共通実装にMaskCompositeを追加。SolidMask 0.5（2×1）とSolidMask 0.75（2×1）をx=1/y=0でつなぎ、multiply → MaskToImage → PreviewImage。左 #808080、右 #606060。ほかadd/subtract/and/or/xorも共通経路です。GPUモデル・任意のPython拡張は別扱いです。
- VOICEVOX、Aivis、楽器の物理出力、各端末のGPU、OSに制限されたキャプチャは前節どおり。iOSだけ任意他アプリをAVSから列挙・指定する経路は設けません。
