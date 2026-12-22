# AVS Next 00.40 — Material Lighting

Foundation 05.36と別系列です。Universal Manager 3.52以上の「ZIP更新（自動判別）」で00.38からのexact-base差分を適用し、Nextを選んでUniversal Builderを使用してください。00.01の単独Managerは廃止しました。署名鍵・Foundation・既存SDK・ユーザーデータは変更しません。

## ソースの公開準備

独自コードのGPL-3.0-only方針と明示適用ファイルは [適用範囲](Docs/licensing/SCOPE.md) に記載します。第三者資産・旧版・Managerには一括適用しません。[対応するソースと検査](Docs/licensing/CORRESPONDING-SOURCE.md)も参照してください。

## 正規ソースの責任境界

- `Flutter/`: 唯一の共通GUI（Material 3）。タイムライン、素材プール、階層、ミキサー、プレビュー、ドック転送。OSごとのGUIコピーは禁止。
- `Core/`: 唯一の共通Rust編集エンジンとC ABI。プロジェクト、素材、配置、階層、編集履歴、音声演算、描画計画。
- `Adapters/Windows`, `Linux`, `Android`, `macOS`, `iOS`: OSごとのFFIローダー、ランナー生成後の接続、対象ビルド・成果物検査。Appleの共通静的ライブラリ接続資産は `Adapters/Apple` に保持。
- `Tools/build.py`: 5OS共通オーケストレーション。OS分岐のビルド詳細は各アダプター。選択したアダプターのバインディングのみを生成ランナーへコピーし、その他の共通GUIファイルが正規ソースとバイト一致することを検査。
- `Tests/`: 実SDKが必要なRust/Dart/C ABIテストと、SDKなしでも実行可能な配布・構成テスト。

Universal Managerは正規ソースを `AVS/Next/AVS-Next` に管理し、ビルド用コピーを `AVS/AVS-Next-Releases/` に作成します。ビルダー自身も `Source` の隣の `BuildWork` に専用作業ディレクトリを作成します。生成されたランナー、Cargo成果物、依存ロック等は正規ソースに書き込みません。デスクトップ実行時には祖先のAVS管理ルートを検出できる場合、プロジェクト・取り込み素材を `AVS/Next/Data` に置きます。管理ルート外・モバイルはOS文書領域にフォールバックします。既存の絶対パス参照の完全な移動互換性は未実装です。

## 00.02の機能

- タイムライン：横ドラッグ中にゴースト表示。離した時に一つのRust Move操作。選択済み素材はまとめて移動。選択クリップ右端は短縮のみ。開始時revisionを検査し古いドラッグを拒否。ロック、親子範囲はCoreの既存検査を使用。縦レーン移動、伸長、スナップ、ドラッグ途中の実時間再生は未実装。
- プレビュー：Coreが現在時刻に有効な配置・祖先と前後関係を算出。Flutterが同一計画から実画像を表示。指定フォルダーのみの表示も可能。レーン先頭を前面とし、同一レーンでは後から追加された配置を前面とする暫定規則。各画像は中央にcontainで表示（変形、合成サイズ、特殊ブレンド、動画、3D、ベクター、GPU共有テクスチャは未移植）。最大32画像を表示し、未対応種別や上限超過を明示。旧形式読取専用インポートでは画像ファイルを自動で開かない。
- 共通Core・ABI v1・保存形式schema 1を維持。`preview` は応答への追加フィールド、`expected_revision` は移動と短縮への任意フィールド。旧コマンドは引き続き有効。

## 対象OSとビルド状況

|OS|接続|現状|
|---|---|---|
|Windows|DLL、Flutter Windows runner|SDK自動準備はManager 3.51、実ビルド未検証|
|Linux|SO、Flutter Linux runner（WSL可）|Linux SDK自動導入未完成、実ビルド未検証|
|Android|ARM64/x86_64 JNI SO、cargo-ndk|Manager SDK再利用、製品署名未統合、実ビルド未検証|
|macOS|Apple static xcframework|MacのXcode/CocoaPods経路、実ビルド未検証|
|iOS|arm64 static xcframework|Macでの署名なし候補、実ビルド未検証|

Windows単体のApple向けFlutterクロスビルドは未実装。既存ManagerのWSL/xtool/Darwin資産を維持し、Flutter AOT・engine・FFI・署名を検証して接続する。成功扱いにしない。GPU wgpu、OS音声出力、Opus、OpenUtau、3D等は後続の共通機能移植対象。

SDKがある開発者用の直接実行は `python -B Tools/build.py windows --run` 等。ただし環境自動導入・更新・署名・履歴はUniversal Managerを利用する。ビルド候補JSONは作業ディレクトリに出力。Flutter/Cargo依存の固定は未完成。

## 00.24 — Folder Image Canvas
- 画像キャンバスはタイムライン上の実フォルダーを指定して開く。フォルダー配下の画像配置をレイヤーとして表示し、入れ子フォルダーの画像も列挙。フォルダー未指定・画像レイヤー未選択時は描画入力を受け付けない。
- 透明960×540 PNGレイヤーをフォルダー内に原子的に追加。ペン・消しゴム・色・ブラシ幅、レイヤー内Undo/Redo、PNG保存。保存時は既存画像ファイルを上書きせず、新しいPNGへアセット参照を切り替え、Core Undo/Redoで旧ファイル参照を復元。
- `Node.visible` を追加（旧プロジェクトはtrue）。フォルダー・レイヤーの表示切替は共通Rust編集コマンド・Undo/Redoに接続し、プレビューでは非表示ノードと非表示祖先を除外。
- 編集可能レイヤーPNGは64 MiB以下、各辺8192px以下、最大32MP。破損・不正PNGは拒否。ABI v1を維持し、JSONコマンドを追加。
- 今回はフォルダー内ラスター画像レイヤー専用。動画・3D・ベクター素材への直接プレビュー描画、外部SVG編集、GPUネイティブ描画は未実装。画像キャンバスと直接プレイビュー描画モードは別機能。

## 検証

`python -B Tests/package_checks.py` と `python -B Tests/platform_adapters.py`。実ビルドはUniversal ManagerからRustテスト、C ABIスモーク、Flutter解析・テスト、対象ビルド、成果物検査を連続実行。開発コンテナにはFlutter/Rust SDKがなく、実コンパイル・実機動作は未検証。

旧形式変換については `Tools/export_legacy.py` と `Docs/CONTRACT-V1.md` を参照。元プロジェクトには書き込まない。

## 00.03
- 既存の5OSアダプター・共通GUI構成を維持。選択素材のレーン変更（フォルダー行のみ移動、内部レーンは保持）、同一親の選択素材のフォルダー化・解除。Rustトランザクション・Undoに接続。
- ラスター配置の座標（表示域の幅高さに対する比）、拡大・回転・不透明度を保存。旧Next JSONは初期値でロード可能。
- 単調時計による画像プレビュー再生/停止・シーク。音声や動画の実再生ではない。
- ドック列数・共通高さ・順序変更。画面幅に応じ列数を制限。自由分割・個別サイズ・永続化は未実装。
- ミキサーから最大30秒の48kHz mono/stereo PCM16/float32 WAV素材をFloat32で合算し、レーンMute/gain・ソースオフセット・サンプルピーク保護を反映したステレオfloat32 WAVを新規出力。既存ファイル上書き拒否。範囲内に未対応の有効な音声/動画/MIDIがある場合は拒否。Opus・リサンプリング・音源合成・リアルタイム出力は未移植。同期試験出力のため処理中はUIが停止し得る。
- 実SDKビルドなし。Native smokeに実WAV/グループ/レーン/変形の検査を追加。

## 00.04
両端の短縮トリム、8–192 kHz WAVの48 kHz窓付きsincリサンプリング。実機音声・GPU未接続。

## 00.05 — Audio Preview & Dock Drag
- WAV素材のタイムライン再生：Rustで48kHz Float32ミックスとピーク保護、最終境界でTPDFディザー付きPCM16へ変換。最大30秒の一時WAVを共通Flutterからaudioplayers 6.8.1（5OS federated plugin）へ渡す。再生前のミックスは別Isolate・別Coreハンドルで実行し、OSプレイヤーの位置を映像タイムラインへ反映。編集やシークで停止、古いジョブは破棄。音声のない画像タイムラインは従来の単調時計を使用。Next/Data/preview-cache内の個別一時ディレクトリは終了後削除（OSファイルロック等の際は残留する場合あり）。
- LinuxビルドにはGStreamer開発パッケージ（Ubuntu: libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev）、再生には対応するGStreamerランタイム・音声サーバーが必要。Linuxアダプターでpkg-config検査。不足自動導入はManagerの次版対象。
- 画像移動モード：選択した表示中のラスター画像をドラッグ、確定時に共通配置変形コマンド。最前面のアルファヒットテストではなく明示選択方式。ドックは長押しドラッグで順序変更（既存の保存ボタンで保存）。
- 未完成：連続/低遅延PCMストリーミング、Opus、MIDI/OpenUtau、動画音声、リアルタイムミキサー変更、GPU共有テクスチャ、自由な分割ドッキング、WSL Appleクロスビルド。実SDK・実機未検証。既存Float32 WAV試験出力は維持。

## 00.06 — Atomic Lane & Block Mixer
- 横・縦のドラッグを共通Moveコマンドで確定。`lane_delta` は任意フィールド、既存コマンドは従来通り。選択した根の相対レーンを保持し、選択フォルダーの子孫の時間だけを連動。範囲・ロック・revision違反は全体を拒否。クリップのPanジェスチャはマウス・タッチ共通。自動スクロール未実装、縦スクロールとの競合は実機検証要。
- レーンのpan（ステレオバランス、中央は従来通り）とsolo（Mute優先、いずれかsoloなら他レーンを除外）を保存。旧schema 1はpan=0/solo=falseでロード。変更時は既存の再生停止方式。リアルタイムフェーダーは未実装。
- 1024フレーム単位のFloat32ミックスに変更。ソースキャッシュ、クリップ範囲、バランスを準備時に計算し、ピーク保護・PCM16ディザーを全ブロックで連続保持。出力PCM全体のバッファは不要。WAV最大30秒・事前生成プレイヤーは維持。入力WAVキャッシュの上限は従来通り。低遅延デバイスストリームではない。
- ドックごとの高さを360〜1200で変更し、ワークスペースごとの設定を既存配置保存に追加。列順の行配置で同じ行の余白は許容。自由分割ツリー、個別幅、OS実機ドラッグ、GPU/Opus、Appleクロスビルドは未完成。

## 00.07 — Transform Handles & PCM Formats
- 選択ラスター画像の表示時、実際のデコード寸法から contain 配置の境界・回転を計算して黄色の8ハンドルと回転ハンドルを描く。8方向とも中心基準の均等拡縮（現行Coreの単一scaleを維持）。押下した操作を固定し、移動/均等拡縮/回転の確定時のみrevision付きSetTransformを1回送信。キャンセル・選択変更・revision変更は破棄。画像が画面外に大きくはみ出す場合にハンドルが重なる制限あり。全素材共通ヒットテストではない。
- 共通WAVデコーダーに符号なしPCM8、符号付きPCM24/32を追加。PCM16とIEEE Float32を維持し、48kHz Float32ブロックミックス、sinc補間、パン・ソロ・ピーク保護を共有。WAVE_FORMAT_EXTENSIBLE、Opus、連続PCMデバイスストリーミングは未対応。
- Flutter幾何テスト、Rust PCM符号・パディングテスト、実FFIミックス試験を追加。SDKがないため未実行。GPU共有テクスチャ・自由ドッキング・WSL Appleクロスビルドは未完成。Manager 3.52とexact-base更新契約、5OS共通ソース構成は維持。

## 00.08
- ラスター画像の矩形ヒットテスト（逆回転・拡大率・前後順）。タップ選択と空白解除を共通GUIに接続。画素アルファ判定や非ラスター素材は未対応。
- ドック相対幅を個別設定し、既存配置JSONへ保存復元。1列時は全幅。自由分割・幅ドラッグは未実装。
- WAVE_FORMAT_EXTENSIBLEのPCM/Float32（通常ビット深度、mono/stereo、対応チャンネルマスク）。不明GUID・部分有効ビット・マルチチャンネルを拒否。
- GPU共有テクスチャ、リアルタイムPCM、Opus、Appleクロスビルドは未完成。

## 00.09 — Axis Split & PCM Pull
- 画像の四辺はローカル軸別の拡縮、四隅は現状の縦横比を保持して拡縮。中心基準。回転済み境界・ヒットテスト・描画を同じ軸倍率へ更新。旧scaleのみのJSONは引き続き読み込み可能。縦横倍率は任意のscale_x/scale_y（絶対倍率）。Undo・revision検査維持。素材種別はラスターのみ。
- 同一行の隣接ドック境界を直接ドラッグ。最小幅を保持し、ペアの合計重みを維持。既存のドック幅設定で保存・復元。自由分割ツリーではない。
- Rust PCMスナップショットを追加。48kHz stereo Float32、最大4096フレームのpull、短い最終ブロックはゼロ埋め。入力キャッシュは従来の制限を維持。openはI/Oを含むためオーディオコールバック外で行う。専用C ABI・Appleリンク保持・Dartラッパーを追加。既存WAVプレイヤーは維持し、デバイス直接出力、リアルタイムフェーダー、Opus、wgpu、Appleクロスビルドは未接続。実SDK/実機未検証。

## 00.10 — PCM Device Stream
- 00.09のPCM Pullを通常再生に実接続。`flutter_soloud: 5.5.2` に固定、Dart 3.11以上。全5OS対応のプラグインのネイティブ出力を共通GUIから利用。Rustのミックス・リサンプリング・ピーク保護は維持。Linuxの旧audioplayers専用GStreamer検査は廃止。新ライブラリの実際のビルド依存・実機出力は未検証。
- PCM producerは専用IsolateでCoreをロードしてスナップショットを作成し、Coreを閉じた後もPCMセッションを所有する。1回1024フレーム、同時pullは1個、転送はTransferableTypedDataでlittle-endian Float32。キュー上限目標8192フレーム（約171 ms、64 KiB、プラグイン内部の別バッファは除外）。再生済みデータ解放型stream、消費時間で補充/画面同期。終端通知・stop/seek/editキャンセル・セッション破棄。実デバイス遅延/アンダーランは未測定。
- 30秒制限は通常再生から除去。WAV試験書き出しの30秒制限・入力キャッシュ上限（単体64 MiB、合計128 MiB）は維持。動画/MIDI/Opusのデコードは未接続。フェーダー変更時は旧ミックスを停止。GPU/自由分割/Appleクロスビルドは未完成。
- SDKなしの構成検査と独立キュー数値検査のみ実行。Flutter/Rust/ネイティブプラグインの実ビルド、長時間実再生、実機検証は未実施。

## 00.11 — Live Mix & Meters
- Live gain, balance, mute and solo snapshots are coalesced and applied on the PCM worker before the next block. 240-frame ramps reduce discontinuities; the queued audio is not rewritten.
- Muted WAV placements are prepared at session open; muted unsupported video/MIDI cannot be enabled during playback. If a WAV input is invalid, preparation reports an error, even if muted.
- Stereo lane peaks are measured after lane gain, master peak after limiter. UI shows latest generated block, not measured device output or a consumption-synchronized meter.
- Project editing other than these mixer commands still stops playback. Queue target unchanged. No Opus, native GPU, Apple cross-build, or native device tests in this release.

## 00.12 — Opus Media
- Common Rust `opus-pure = 0.2.4` (requires Rust >=1.88), Ogg Opus mono/stereo decode into 48 kHz Float32. Existing WAV and PCM stream/mixer remain. Compressed input limit 64 MiB, retained decoded PCM 64 MiB per asset / 128 MiB total; temporary input, decoder and allocation overhead are additional.
- Explicit compact WAV import at target 160 kbps, original external file unchanged, staged WAV copy removed after successful registration. Regular import preserves originals and avoids lossy re-encoding. Codec pre-skip/end trim and encoder flush. Mixed Opus export is limited to 30 seconds (like WAV), uses block mixer. Both operations run on isolated worker with separate native engine. WAV source conversion applies shared peak guard; no original project asset is silently replaced.
- Opus is lossy and not a replacement for lossless masters. MP3/FLAC, video audio, MIDI and generated speech automatic Opus storage remain unconnected. No GPU wgpu/texture changes. Rust/Flutter compile and real playback remain unverified.

## 00.13 — GPU frame proof
Explicit GPU still-frame dialog uses wgpu 0.19.4 on Vulkan/Metal/DX12. Uses the existing ordered raster plan, nearest-neighbor inverse transform, per-layer opacity and opaque black background. Readback into Flutter (not a shared texture). No software GPU fallback. Maximum output 1024 pixels per axis, 32 layers, source dimensions 4096 per axis. Normal editing and audio path unchanged. Rust/Flutter/device builds not verified here.

## 00.14 — GPU Cache & Live Preview
- GPU mode in the existing raster playview is opt-in. Render request is keyed by ordered source paths, transforms, and output size. At most one outstanding frame per preview; 125 ms scheduling interval; obsolete frames are discarded. During drag, pending render or failure, the Flutter raster path remains visible and is explicitly identified. Toggle OFF/ON to retry or refresh an externally replaced source. Maximum live readback side 768 px; still-frame proof 1024 px. No real-time video/zero-copy claim.
- Native renderer serializes use across isolates. Device/pipeline/uniform reused, canvas/readback buffers reused at matching size, source RGBA storage buffers cached by path, length and modification time (32 entries / 128 MiB retained source buffer cap; driver and temporary allocations extra). LRU eviction; changed source metadata causes upload. Bilinear interpolation of premultiplied RGB/alpha in encoded color space. GPU cache released when preview is disabled/disposed or still-frame dialog closed; explicit `avs_next_gpu_release` C ABI. No guarantee of GPU hardware execution until hardware smoke test.
- Existing CPU/Flutter preview remains underneath the readback layer, so GPU mode is not yet a performance optimization for the whole application. No shared textures, GPU video decode, 3D, free dock tree or Apple cross-build in this release.

## 00.15 — GPU PNG Sequence
- Full timeline raster sequence export starts at the playhead; UI offers 24/30/60 fps, 640×360 or 960×540, up to 300 frames. Core accepts 1..1024 per axis. Time sampling uses integer floor(i*tick_rate/fps), frame count ceil(duration*fps/tick_rate). Output is PNG images plus sequence.json, not a video container or audio export. UI explicitly shows capped range before export.
- Reuses the native GPU compositor and existing layer/ancestor order; identical adjacent layer plans reuse the previous PNG bytes, and gaps output opaque black. Requires at least one sampled raster image. Any placed unsupported visual overlapping the range rejects the job. Audio/MIDI are not rendered by this visual-only output.
- Dedicated native Engine snapshot on an isolate, serialized with live GPU preview. Source length/mtime checked before and during export, not cryptographic integrity. Temporary sibling .partial directory is removed on normal errors and renamed at completion; process kill or filesystem failures may leave partial directory. Existing destination refused; output path created in Next/Data/exports (mobile app sandbox). No cancellation after start, no per-frame progress, no shared texture or video decoder.
- SDK-free package/adapter tests only; actual Rust/Flutter compile, hardware GPU and sequence output unverified. Optional hardware smoke exercises blank/image/duplicate frames and decode failure cleanup.

## 00.16 — GPU AVI Audio Mux
- GPU export dialog offers AVI (default) or existing PNG sequence. Raster GPU output is staged as PNG, converted to MJPEG quality 90, and muxed into AVI 1.0 with 48 kHz stereo PCM16 from the same Rust offline mixer (WAV/Opus), including silence if no audio. No external FFmpeg runtime or OS-specific GUI required. Adjacent identical PNG bytes reuse the JPEG. Audio is interleaved per frame; 24/30/60 fps are exact divisors of 48 kHz. The final partial frame is padded with digital silence; output duration is ceil(requested frames)/fps. Existing peak protection and PCM16 TPDF quantization are reused.
- Output directory contains movie.avi and movie.json; temporary PNG sequence removed before publication, normal failures clean staging. Existing destination rejected. Maximum 300 frames, 1024 px/axis, AVI 512 MiB; UI 640x360/960x540. Temporary PNGs can consume additional disk space. Unsupported visuals and audible unsupported audio reject the job. Requires at least one active raster. Not MP4/H.264, source video decoding, GPU hardware encode, or zero-copy; iOS/native playback compatibility not verified. Rust/Flutter and GPU execution not run in this environment.

## 00.17 — Direct Movie Export & Control
- Shared GPU frame walker feeds RGBA directly into JPEG/AVI and PCM mux; no intermediate PNG files for AVI. PNG sequence output remains available.
- Frame-count progress and cooperative cancellation through a private sibling export job directory. In-flight GPU/codec work is not forcibly interrupted; final publish is guarded and partial output is removed on ordinary cancellation.
- Existing 300-frame/512 MiB limits remain. No MP4 or video decoding added.

## 00.18 — AVI Source Playback
- Import the exact AVS AVI 1.0 profile (MJPEG, 24/30/60 fps, stereo 48 kHz PCM16 interleaved; 300 frames, 1024px per axis, 512 MiB). Indexed chunk scan with bounded reads; JPEG decode on CPU, image composition on GPU. AVI is not a general video codec.
- Video uses placement start and source-in for rational frame sampling, cached by source file/frame. In live GPU mode only the latest completed frame of the same scene can remain visible during playback, labelled delayed; paused seek requires an exact request. No shared texture or guaranteed playback FPS. Existing direct image handles remain image-only; AVI numeric transform dialog and timeline edits supported.
- Embedded PCM uses the existing mixer/stream and AVI export. Extending past source duration holds the last video frame and yields silent audio. Default placement duration is rounded down to the project tick (less than one tick truncated). AVI source duration bounds and embedded audio are not separately editable yet.
- Independent FFmpeg fixture and Rust/FFI/Flutter regressions added; compilation and GPU execution still unverified.

## 00.19 — Video Transform & Longer Export
- AVI metadata adds width/height, older 00.18 metadata is upgraded best-effort on project load. Missing files do not prevent project load. Same rotated selection/handles for video and images; GPU-only drag submits pending transform at the existing 125 ms cadence. Last frame during drag is retained only for the same ordered sources and source times, marked delayed; commit requires existing revision and one undo transaction.
- AVI source, AVI export and PNG sequence accept up to 1800 frames (75/60/30 s at 24/30/60 fps). AVI cap remains 512 MiB; reserve complete index space; PNG sequence has cumulative 2 GiB cap, checked after each write. 1024px/axis limits remain. No MP4/zero-copy or native compile claims.

## 00.20 — Split Edit & Dock Tree
- Atomic selected-clip split at playhead: source offset, stacking, parent/lane and transform retained; folders and boundary/out-of-range splits rejected. Undo/redo as one project operation. PCM phase now uses a signed source-to-timeline offset; non-default tick rates can differ by one sample from old rounding, but splits retain the same mapping.
- Optional nested split-tree workspace: move a dock to any other dock edge by drag or menu, resize dividers, save/restore per workspace. Narrow windows stack horizontal branches vertically without changing the saved topology. Existing grid remains available; switching off free split discards that preset tree, not the saved layout files.
- No new codec, GPU sharing, native build, or runtime verification claims.

## 00.21 — Dock Tabs & Duplicate Clips
- Drop a dock at the center of another (or use its destination menu) to group them into tabs; activate a tab, drag the active dock to an edge to detach, or hide a dock and collapse its group. Only the active dock is mounted. Inactive UI-local state may reset; project state is preserved.
- Grid/free-split toggle retains the split tree per workspace. Save/restore keeps active tab and inactive split modes; 00.20 layout files still load. Do not load tab groups into earlier versions.
- Duplicate selected non-folder clips at playhead in one transaction; earliest start aligns to the playhead and all relative times, source offsets, parent/lane and transforms are retained. Copies reference existing assets, are appended in original relative order, and become selected. Reject stale revision, locked nodes/ancestors and out-of-parent copies atomically. Overlaps allowed; folders not duplicated.
- No new external libraries. No MP4, shared texture, new platform build or native runtime claims.

## 00.22 — Vector Studio
- Native AVSV document: normalized rectangles, ellipses and triangles, ordered back-to-front, 8-bit RGBA, up to 64 shapes, fixed 960×540 canvas and 128 KiB document cap. Shape creation, selection, drag, position/size/color/opacity, reorder and deletion in a modal editor opened from the common Vector Studio dock. Native AVSV import and static SVG export, not generic SVG import/rendering.
- Core validates native assets. Re-edit creates a new immutable file and replaces the existing asset reference in a single undoable transaction (all placements of that asset update; reject locked placements or ancestors and stale revisions). Prior files retained for undo and prior saved projects; no automatic garbage collection yet. Saving a project stores file references as before.
- Native vectors are CPU-rasterized with four subpixel samples and straight-alpha source-over, uploaded to the shared GPU cache, and composed with the same placement transform and sequence/movie renderer as images/AVI. GPU-only live preview still uses bounded readback; clip hit-testing uses the full rectangular canvas, while shape hit-testing in the editor uses exact analytic shapes. No Bezier paths, strokes, gradients, text, freehand or GPU vector tessellation yet. No new dependencies.
- Added Rust raster/validation tests, FFI replacement/undo tests, Flutter document/geometry tests, optional hardware vector composition and PNG/AVI export tests. Native compilation and hardware execution not verified in this environment.

## 00.23 — Bezier Stroke
- Native AVSV extends schema 1 with `kind: bezier`, exactly four normalized local points and stroke width 1–64 canvas pixels. Earlier basic shape files still load; old readers reject curve documents. One open cubic per shape; no closed fill or chained path yet.
- Common editor adds curve creation, direct endpoint/control-point drag, line width, stroke color/opacity, existing reorder/size/position and SVG cubic path export. Points remain in the shape rectangle; stroke clips to canvas. The editor hit test follows the stroke, not its bounding box. Clip-level hit testing remains canvas-rectangular.
- Rust raster uses 32 straight segments, round caps/joins and unions four-sample masks before blending once per shape; prevents excess alpha at segment joins. SVG exports the analytic cubic; minor differences from the finite polyline raster can occur. Existing vector asset replacement/undo and GPU composition reused. No new dependencies. Native compilation and execution not verified.

## 00.25 — Pressure Brush & Safe Save
- 共通画像キャンバスでペン筆圧を線幅へ変換（0.15〜1倍）、指・マウスは一定幅。反転ペンは消しゴム。
- タップ点描、単一ポインター、キャンセル時は未確定ストローク破棄。ストローク単位で一度だけ合成し、不透明度5〜100%、消しゴムはDstOut。
- 画像レイヤー確定はフォルダーID・配置ID・素材パス・編集リビジョンの照合。新規作成にもフォルダー照合を追加。
- 32画像・1024ストローク・32768サンプルの上限。PNG確定は960×540。未確定描画はレイヤー切替で破棄される。Flutterの筆圧・描画テストはSDK不足で未実行。

## 00.26 — Color Circle & Layer Isolation
- 画像・ベクター共通HSVカラーサークル、色相リングと彩度/明度、確定/取消、既存アルファ維持。
- 画像の編集中ストロークは配置ID単位で表示。共有画像の編集確定は選択配置のみ新しい素材参照へ分離（単独参照の場合は既存素材参照を更新）。Undo/RedoはCoreの履歴を利用。
- 同一フォルダー・同一レーン内で隣接する画像配置の順序交換と共通transform.opacityによる不透明度。配置位置・拡縮・回転は従来のプレイビューで操作。画像キャンバスは素材座標で表示し、タイムライン時刻や配置変形を反映しない。
- 狭幅時はレイヤー選択をドロップダウンへ変更。上限32表示配置、960×540固定。合成モード・PSD・実機は未検証または未実装。

## 00.27 — Layer Blend
通常・乗算・スクリーン・オーバーレイ・比較（暗／明）を素材配置の blend として保存。画像キャンバスとGPU合成、PNG/AVI書き出しへ接続。非通常合成時はGPUプレビュー必須（失敗時に通常合成で代替しない）。GPU内は透明のpremultiplied RGBAを保持し最終パスで黒背景に合成。8bit中間量子化・符号化RGBであり、色管理や透過出力は未実装。旧プロジェクトは通常合成。旧版で新規合成設定は保持されない。

## 00.28 — Eyedropper & Brush Control
- 共通画像キャンバスのスポイトは表示レイヤーの合成色、または選択レイヤーの素材色（未確定ストロークを含む）を取得。市松模様は除外し、透明画素では色を変更しない。選択レイヤー方式は配置不透明度・合成モード適用前の色。採色は960×540の一時描画、RGBA直色取得で行い、一度に1件。採色中にレイヤー構成が変化した結果は破棄。ブラシ不透明度は維持。
- 消しゴム強度5〜100%（ペンと共通の不透明度値）。ストローク内で一度だけDstOut合成。反転ペンも同じ強度を利用。ペンアップ時の最終位置を補完し、最終有効筆圧を使用。描画途中のツール・サイズ・不透明度変更を禁止。
- 新規依存、Rust ABI、保存スキーマ、OS別GUI変更なし。採色は画像キャンバス内のみで、GPUプレイビューや画面全体の採色は未実装。Flutter実行試験未検証。

## 00.29 — Primitive Mesh Studio
- 3D制作ワークスペースの「3Dプリミティブ」から立方体・四角錐を作成・再編集・配置。AVSM JSON（4 KiB上限）、XYZ回転・拡縮、RGB、固定正投影。正面・右・上・斜めボタンはカメラではなく素材回転を変更。
- Rust CPU三角形ラスタライズ＋深度バッファ、固定照明、透明背景。GPU合成、PNG連番、AVI出力、配置変形・合成モード・Undo/Redoを共通利用。
- 編集ダイアログのワイヤーは表示のみ。凸プリミティブ限定のFlutter近似表示で、最終Rust描画と画素一致は保証しない。
- 3D間の深度合成、自由メッシュ編集、GLTF/OBJ描画、GPU直接3D、カメラ/照明編集、アニメーションは未実装。既存保存済みドック配置では追加メニューから開く。
- Rust/Flutter/実機未検証。

## 00.30 — Indexed Mesh Edit
- 3D編集ダイアログにオブジェクト／頂点／辺／面モード。要素をタップで単一選択、ローカルXYZ ±0.1、選択三角形の法線方向へ +0.25 押し出し。辺は三角形の辺（内部対角線も含む）。押し出しは元面を新しい三角形に置換し側面6三角形を追加。形状Undo（32件）、プリミティブへの復帰、確定時は既存素材更新の共通Undo/Redo。
- AVSM schema 1は従来通り。schema 2はvertices/facesを追加、最大128頂点・256三角形、頂点各軸[-4,4]、64 KiB上限、非有限値・範囲外・退化面を拒否。schema 2の旧版読込不可。素材回転/拡縮/色は既存仕様を維持。
- Rust深度描画は明示メッシュを使用。GPU合成／PNG・AVI出力は既存経路を再利用。編集ダイアログは面の平均Z順の近似表示、頂点/辺は奥の要素も表示し選択可能、面はタップ位置の補間Z最大を選択。固定正投影、画面外はクリップ。自由カメラ・複数選択・四角形面・衝突/自己交差検査・GPU直接3Dは未実装。Rust/Flutter SDKなし、実行試験未検証。

## 00.31 — Mesh Multi Select & Presets
- Multi-select vertex/edge/face, all/clear, deduplicated local translation.
- Cylinder (26 vertices, 48 triangles), sphere (62 vertices, 120 triangles), closed indexed geometry.
- Selected triangle centroid subdivision; boundary edges unchanged; atomic limit validation. Geometry Undo/Redo (32 each); one triangle extrusion only.
- Existing AVSM loads; new primitive names not understood by older releases. CPU raster, fixed projection. Native SDK checks pending.

## 00.32 — Mesh View & Axis Drag
- 独立した編集視点（回転・パン・50〜500%ズーム・7方向・リセット）。視点はAVSM保存・最終描画に反映しない。
- 選択要素の重心にローカルXYZガイド。軸選択後のドラッグを投影軸で逆算し、元形状から移動。1ドラッグ1履歴、キャンセルで復帰。視線方向の軸はドラッグ不可。
- 正投影・単一オブジェクト・CPU最終ラスタライズは維持。直接ギズモを掴む操作・複数オブジェクト・外部形式は未実装。

## 00.33 — OBJ Mesh Interchange
- 素材プールと3D制作ドックからOBJの形状を編集可能なAVSM schema 2に変換。XYZ頂点、三角形・平面凸多角形、正負インデックス、UV/法線参照の検査。形状のみ、最大128入力頂点・256出力三角形・256 KiB。前方参照、凹面・非平面・自己交差多角形、自由曲面は拒否。
- 未参照頂点を除き、境界ボックスの中心を原点、最長辺を2に正規化。元OBJは変更しない。グループ統合、UV/法線/MTL/テクスチャ非保持を確認ダイアログで明示。外部MTLは開かない。既存素材・編集・合成・保存経路を使用。
- 3DドックのOBJ出力は素材の回転・拡縮を頂点に焼き込んだ形状のみ。配置変形やマテリアルは含めない。再取り込みは再正規化するため寸法・原点の完全往復は保証しない。GLTF/GLB・複数オブジェクトは未対応。SDK実行未検証。

## 00.34 — glTF Geometry Interchange

GLB 2.0および埋め込みバッファ型glTFを素材プール・3D制作ドックから取り込み、既存AVSM schema 2へ変換する。単一シーン・単一ノード・単一メッシュ・単一TRIANGLESプリミティブ、FLOAT VEC3 POSITION、任意のunsigned byte/short/intインデックス。非インデックス三角形も対応。TRSを形状へ適用（負スケール時は面順を反転）、境界ボックス中心・最長辺2に正規化。GLB形状出力はAVSMの回転・拡縮を焼き込む。元データ、タイムライン配置は変更しない。入力最大1 MiB、128頂点・256三角形。外部バッファ、行列、階層、複数プリミティブ、スキン、モーフ、アニメーション、拡張、UV・色・法線・材質・テクスチャの保持は未対応。外部参照を読み込まない。実SDK/実機未検証。

## 00.35 — 階層付き形状の取り込み
- GLB / 埋め込みglTFの単一シーンに含まれる最大32ノード・32プリミティブ（インスタンス込み）、深さ16までの親子TRSを適用。各形状を一つのAVSM schema 2へ統合し、全体の境界で正規化する。共有メッシュの複数配置は個別の頂点へ展開、負の拡縮の累積符号により面順序を補正する。循環・複数親・範囲外参照・容量超過は拒否。
- AVSMは最大256頂点・512三角形・128 KiBへ拡張。OBJ/glTFの変換、Flutter編集、Rustの検証を同じ上限に統一。旧AVSMを読み込めるが、旧版の上限を超えた新素材は旧版で読めない。
- 階層自体や個別オブジェクト名・マテリアル・UV・テクスチャ・スキン・アニメーションは保存しない。外部バッファ・matrixノード・複数シーンは未対応。CPUラスタライズとGPU最終合成を維持。実コンパイル・実機は未検証。

## 00.36 — 独立形状編集
- 共有頂点の接続成分を独立形状として検出。3D編集の独立形状モードで面ヒットまたは一覧から選択、複数選択、既存XYZ移動・軸ドラッグ、個別頂点中心を基準とするXYZ回転・拡縮、複製・削除、別プリミティブ追加に接続。形状追加はローカルX=2、半分の寸法、複製はX+0.5。位置の自動衝突回避はしない。
- 形状変更をAVSM schema 2の頂点・面に反映し、既存の形状Undo/Redoおよび素材確定に接続。最後の形状の削除は禁止、容量超過・範囲外・退化は既存検証で拒否。未参照頂点は独立形状に含めず、削除時に整理する。
- 元glTFのノード階層、独立オブジェクト名、材質・個別変形行列は保存しない。共有頂点でつながる形状は同じ成分。インデックスを共有しない接触形状は別成分。全体の最大256頂点・512三角形・128 KiBは維持。CPU 3D描画、GPU最終合成、ABI・保存形式は変更なし。実SDK・実機未検証。

## 00.37 — 保存用カメラ・照明

- 3D編集ダイアログの「レンダー カメラ・照明」に独立した近似プレビュー、正投影/透視投影、X/Yカメラ回転、光の方位/仰角、環境光を追加。編集用視点と素材の変形は独立。
- AVSMのschema 1/2に任意の `render` 設定を追加。省略時は従来の投影・照明を維持し、リセットで項目自体を除去する。旧版は設定付き素材を読めない。形状編集Undo/Redoでは現在のレンダー設定を維持、確定後のプロジェクトUndo/Redoは従来経路。
- 固定距離16、焦点スケール92×16の透視投影。許容範囲の頂点はカメラより手前に来ない。透視時の深度判定は逆距離をスクリーン座標で補間。既存CPUラスタライズ→GPU合成・PNG/AVI書き出しへ接続。
- 照明はカメラ相対の単一方向光＋環境光、影・PBR・複数光源・自由カメラ位置・GPU直接3Dは未実装。GLB/OBJ出力は形状のみ。Flutter表示は面の平均深度ソートによる近似で、Rustの画素判定とは一致保証なし。

## 00.38 GPU三角形ラスタライズ

AVSMは既存wgpuデバイスのグラフィックスパイプラインへ接続。CPUは検証・座標変換・面照明・頂点列生成、GPUは三角形のカバレッジ・Depth32Float深度テスト・RGBA8Unorm出力を担当。960×540の色テクスチャからGPU上の既存合成バッファへ転送し、素材画素のCPU読み戻しを省く。素材変更時のみ再ラスタライズし、キャッシュを再利用。最終フレームは引き続きCPU読み戻し。プレビューの3D数値はキャッシュミス時のGPUラスタライズ回数（成功したフレームの統計）。CPU参照描画は試験用に保持し、GPU失敗時に隠れて代替しない。異なる素材間の奥行きはタイムライン順。編集ダイアログは従来の近似表示。SDK・実機がないためRust/WGSLコンパイルとGPU動作未検証。

## 00.39 — GPU座標変換・面照明

AVSMの未変形三角形を1インスタンス36バイトで転送し、80バイトの設定をuniformに格納。GPU頂点シェーダーで素材XYZ拡縮・回転、カメラ回転、正投影/透視投影、面法線・方向光・環境光を計算する。CPUは検証、形状展開、光方向・ラジアン準備のみ。CPU参照描画は比較用に保持。既存深度・透明合成・キャッシュ・書き出し経路は変更なし。float32精度や境界画素はCPU参照と差が出る可能性がある。実SDK・GPU未検証。

### Next 00.40 — Material Lighting
AVSM render settings optionally store specular, roughness, emission (each 0..1), unlit (bool). Defaults 0, .5, 0, false retain old diffuse shading and omit the new keys in Flutter. GPU uniform remains 80 bytes: scale.w=specular, rotation.w=roughness, light.w=unlit, rgb.w=emission. Flat Blinn-Phong approximation with a constant camera-relative view vector and exponent 128-124*roughness; emission is additive base color, not a light source. CPU reference and Flutter render preview share the formula. No PBR, UV, textures, per-face material, external material interchange, or physical light transport. New nondefault fields are not readable by old strict readers.

### Next 00.41 — Material Slots
Avalonia `StudioMeshMaterialsFix64` の材質スロット・面割当契約を Next に移植。標準スロット0は従来の素材RGBと00.40の照明効果を継承し、最大15追加スロットにRGB・光沢・粗さ・自己発光・照明なしを保存。共通3D編集の面／独立形状選択から割当・使用面選択・追加・削除、共通カラーサークルとUndo/Redoに接続。削除は標準に戻して後続番号を詰める。押し出し・中心分割は親面の材質を継承、形状複製は元面、削除は残存面、追加形状は標準。プリミティブ再生成は割当と追加材質を初期化する。未知のトポロジー変更は明示的な対応がなければ拒否。
AVSM schema 1/2 の任意 `palette:{slots,faces}` を厳格検証。旧素材は変更なし、材質付き素材は旧版では読めない。GPUインスタンス64バイト（座標36、RGB12、効果16）、uniform80バイトを維持。GPUシェーダーとCPU参照、Flutter近似表示へ面ごとに接続、従来のGPU合成・書き出し経路を再利用。材質名、透過、PBR、UV、テクスチャ、GLTF/OBJ材質保持、シェーダーノードは未移植。Rust/Flutter/WGSL実コンパイル・GPU・実機は未検証。

### Next 00.42 — Smooth Normals
Avalonia `StudioMeshEditing480.CornerNormals481` / `Recalculate481` と `StudioMeshFix55.Flip479` から共有辺ファンと面の向きを移植。共通3D編集のシェーディング・法線パネルでフラット（0°）、スムーズ（180°）、角度指定（既定30°）を選択。ローカルの共有辺が2面だけで面角度がしきい値内の場合に角を連結し、面積重み付き法線を再計算する。頂点のみ接する面、非多様体辺は接続しない。オブジェクト/面/独立形状選択から面を反転、閉じた連結面全体の向きを内側/外側へ統一できる。開放面・部分選択・矛盾した向き・体積ゼロはエラー。面番号・材質スロットを維持し、形状/材質Undo/Redoを共用する。
AVSM schema 1/2 に任意の `smooth_angle` (0..180) を追加、0は省略し旧素材と互換。旧リーダーは非既定値付き素材を読めない。GPUインスタンス100バイト（従来64バイト＋角法線36バイト）、逆転置相当の変換、透視補正付き補間、フラグメント照明。Flutter編集ビューは頂点色の近似表示。個別面のスムーズ指定、手動シャープ辺、論理四角面、カスタム法線、OBJ/glTF法線の入出力、UV/テクスチャは未移植。実コンパイル、GPU、実機未検証。

## 00.43 — UV Editor
- Avalonia `StudioUvEditor461` の角単位UV、島、同一位置・UVの選択、中心変形、共通縮尺パッキングを移植。Nextは論理四角面メタデータがないため共有辺でつながる同方向のほぼ共面三角形をチャート化。球体の曲面は多数の島に分かれる。手動シーム・調和展開・最適化は未移植。
- 3Dメッシュ編集内のUVエディター：自動展開、島パック、UV解除、島・頂点選択、複数選択、3D面選択からの同期、ドラッグ移動（終了で確定）、回転・拡縮、Undo/Redo。UVの格子は2D編集ガイドであり3Dテクスチャではない。
- AVSM schema 1/2 に任意 `uv` を追加（面順に3組の[U,V]、有限・±100以内）。旧素材は従来通り。形状移動・変形、材質、法線と共存。中心分割はUV重心を追加、法線反転で角順を交換、独立形状の複製/削除で対応維持（複製は重なるため必要に応じてパック）。押し出し・形状追加はUVがある場合は拒否し、プリミティブ再生成はUVを解除。
- OBJ の `vt` および `v/vt`・`v/vt/vn` に対応。負の参照も保持。3成分vtのWは保持しない。UV付き/なし混在は明示拒否、MTL・画像・法線は引き続き非保持。GLB/glTFは形状のみ。GPU/CPU描画は従来の照明・材質を保持しUVをまだサンプリングしない。
- 128 KiB・256頂点・512三角形制限、ABI、GPUレイアウト、全OS共通GUIを維持。UV付き素材は旧厳格リーダーでは開けない。独立参照検査とステージングのみ実行、Flutter/Rust実コンパイルおよび実機は未検証。

## Next00.44 — Base Color Texture
- Avalonia側 `StudioTexturePaintFix66` の自己完結ピクセル資産の考え方と `StudioTexturedMeshE11e3` のUV付き材質経路を参照し、Nextの既存AVSM/UV/材質/GPU基盤にベースカラーテクスチャを追加。ペイント機能自体やGLB画像保持は未移植。
- 3D編集のベースカラーテクスチャから画像を選択、元画像は16 MiB・4096×4096以下、長辺256以下へ縦横比を維持して縮小。透明部分は白と合成し、アニメーション画像は最初のフレームのみ。AVSM内にRGB8 hexを保存し外部画像を参照しない。1素材につき1枚、面材質ごとの色で乗算。UV未設定時は自動展開。UV解除にはテクスチャを先に解除。Undo/Redo、保存、既存の面編集・素材置換を利用。プリミティブ再生成はUV/画像も初期化。
- Flutterの3D編集プレビューはImageShaderによるアフィンUV・頂点照明、UV編集背景は画像。最終GPU描画は既存wgpuパイプラインで透視補正、最近傍クランプ、UVのV上向き、RGB乗算後に材質照明。テクスチャなしは白1×1を使用し従来色を維持。インスタンス124バイト（従来100＋UV24）、FFI ABI 1は維持。AVSM上限は1 MiB、頂点/面上限は不変。
- テクスチャ付きOBJ/GLB出力は画像の黙示的消失を防ぐため拒否。個別スロット画像、画像フィルタ/MIP、アルファ透過、PBR、テクスチャペイント、GLBテクスチャ入出力は未対応。SDK・GPU・実機未検証。静的検査・独立参照計算・模擬ステージングは別々に記録。

## Next00.45 — Material Textures & Paint
- 00.44の素材共通 `texture` を標準マップとして維持。追加材質の `palette.slots[i].texture` は任意の独立RGB8画像。未設定は標準マップ、標準もなければ白。材質の削除・面割当・分割・複製に既存のスロット契約を再利用。UV背景は選択材質の有効マップ。旧AVSMは読めるが追加材質テクスチャ付きの新ファイルは旧版では読めない。
- 長辺上限256→1024、各素材合計2097152画素、AVSMファイル上限16 MiB。外部画像なし、透明は白に合成、未圧縮RGB8 hexのまま。1024画像は旧256の16倍の画素数。材質ごとに別のネイティブ2Dテクスチャを用意し、実際に使用されるマップのみGPUへ転送。連続した同じ材質マップの面をバッチ化し元の面順と深度の同値時優先順を維持。124バイトインスタンス、80バイトuniform、既存WGSL、ABIを変更しない。CPU参照、Flutter近似プレビュー、書き出しに同じ選択規則を接続。最大512 draw runs。テクスチャフィルタ・圧縮は未対応。
- Avalonia `StudioTexturePaintFix66` の円形スタンプ、連続補間、キャンセル、履歴上限を参考に、画像上での不透明ペイントダイアログを追加。共通カラーサークル、1〜128px、白塗り消去（アルファ消去ではない）、ストローク単位Undo/Redo各8、適用時に共通メッシュ履歴へ1件登録。未設定時は標準画像のコピーまたは256×256の白画像。タッチ/ペン/マウス共通Pointer経路、直接3D面へ描く機能、筆圧、UV島重ね表示は未対応。メッシュ履歴は最大32件かつ各履歴リスト合計8Mi画素。画像付きOBJ/GLB出力は引き続き拒否。UV付形状追加/押し出しの旧制限維持。
- 検証: Python参照計算、静的接続検査、5OS模擬ステージングとManager厳密差分適用。新規Rust/Flutter単体テストと実GPU FFIスモークケース追加、SDK不在のため実コンパイル・実GPU・実機は未実行。大画像編集速度、メモリ実測も未検証。

## Next00.46 — glTF Material Interchange
- Avalonia `StudioMeshMaterialsFix64.SurfaceGlb505` の材質単位プリミティブと角UVの考え方を移植。GLB 2.0 / 自己完結型glTFで静的形状、TEXCOORD_0、面材質、RGBベースカラー、粗さ、埋め込みPNG/JPEG、KHR_materials_unlitを変換。GLB・埋め込みglTF両方の出力を共通3Dドックに接続。AVSMの既存保存・GPU経路を変更しない。
- Khronos glTF 2.0仕様（https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html）に合わせV反転、線形色係数↔sRGB8を変換。UVはfloatまたはnormalized u8/u16。負TRSで面と角UVを同時反転。ノード内の同一POSITIONアクセサ/頂点番号は共有。出力は材質ごとに面をグループ化し角UVが異なる頂点を分割するため、面順序・頂点数・編集トポロジーの完全往復は保証しない（取込最大256頂点/512面、32プリミティブ、16材質、32MiB）。AVSの正規化も維持。
- 標準テクスチャの継承が非画像材質へ漏れないよう非画像材質をslot0へ、全画像材質時は最も共有される画像をslot0へ。画像は既存1024px/合計2097152画素・RGB8白合成上限を維持。PNGは無損失RGB8/zlib/CRC、4バイト整列、出力画像は使用材質のみ。サンプラーは最近傍/クランプに統一し、繰り返し・ミラーで範囲外UVを持つ画像材質は拒否。未指定UVの非画像面は混在時にゼロを割当。埋め込みのみ、外部URIや複数バッファ、行列、透過材質、追加PBRマップ、スキニング、アニメーションは非対応。法線、材質名、階層、頂点色、複数UVセット、完全なPBRは非保持。メタリック→光沢、発光→スカラーは近似、出力のmetallic=0（光沢は移送しない）。色・照明の画素一致は保証しない。OBJ画像出力は未対応のまま。
- SDK実行、実GPU、Blender実往復は未検証。独立fixture、Flutter実行用テスト、静的接続検査を追加。UI上のリリース番号00.43→00.46も修正。


## Next00.47 — Normal & Bump Maps
- Avalonia `Program.cs` の `ProjectObjFacesV168` 内の接線/従接線計算を参考に、素材共通のRGB8接線空間法線画像をAVSMへ追加。`normal_map` と任意 `normal_strength` (0..2、既定1)、UV必須、既存の合計2097152画素/16MiB制限を共有。画像は不透明、1024px以下に縮小。UVのVは上向き、128/128/255は厳密な中立値。高さ画像はRGB輝度を高さとしてUV差分（振幅0.02）から法線へ一度変換する。高さ原本や非破壊バンプ編集は保持しない。
- 共通3D編集に画像選択、高さ画像変換、強度、解除、画像プレビューを追加。履歴、保存、UV変形、材質、法線を維持し、プリミティブ再生成で画像を初期化。Flutterは頂点サンプル近似。wgpuは面のUV差分と変換済み辺から接線・鏡像符号を計算し、補間法線へ直交化して画素単位に法線画像を適用。退化UVやゼロ長ベクトルは従来法線を使う。照明なしでは無効。GPUは線形RGBA8データ、最近傍クランプ、追加binding 2、uniform 80→96B、インスタンス124B/ABI 1維持。CPU参照にも同じ操作を追加。旧AVSMは互換、新フィールドは旧厳格リーダーで拒否される。
- 材質別法線画像、MikkTSpace、glTF normalTexture入出力、PBR、変位、非破壊バンプ、画像色プロファイルの厳密管理、ミップマップは未対応。法線画像付きOBJ/GLB/glTF出力はデータ消失防止のため拒否。SDK実コンパイル・実GPU・実機は未検証。

## Next00.48 — PBR Scalars
- Avalonia `StudioMeshMaterialsFix64.Material` と `StudioModelingRender452` の直接光GGX、`Program.cs` のSchlick/Smith照明を参考に、標準・各面材質に任意の `pbr` (既定false)、`metallic` (0..1、既定0)、`occlusion` (0..1、既定1) を追加。既存 `roughness` と `emission` を再利用。旧AVSMは同じ非PBR分岐と既定値で読込。PBR設定を含むファイルは旧版の厳格リーダーでは読めない。
- 直接光GGX/Schlick Fresnel/Smith-Schlick visibility、誘電体F0=0.04、粗さ内部下限0.045、RGBを線形光へ変換し材質色・テクスチャを乗算、出力sRGB。PBR時AOは近似拡散環境光だけを減衰し、直接光には影響しない。既存法線マップ適用後に照明計算、unlitと従来照明は変更しない。GPUインスタンス124→136B、旧124Bを先頭に保持し末尾にmetallic/AO/PBRフラグ3f、uniform96B/ABI1維持。CPU参照にも実装。Flutter編集プレビューは従来のアフィンUV・頂点照明近似（画像色と反射の画素単位合成はGPUのみ）。
- 共通GUIにPBR切替、メタリック/AO数値スライダー、既存粗さ・発光を接続。標準材質と追加材質の設定を保存、形状履歴で材質を復元（カメラ/光源方向・環境光は現在値を維持）。GLB/自己完結型glTFのmetallicFactor/roughnessFactorを数値として保持し、取込材質はPBRを有効にする。従来非PBRのGLB出力は以前と同じmetallic=0。数値AO≠1の有効PBR材質はglTF出力拒否（画像AOに未変換）。発光RGB、透過、法線画像出力の既存制約は維持。
- 未対応: MR/ORM/AO画像マップ、材質別法線マップ、MikkTSpace、透過・屈折、IBL/HDR環境反射、実際のAO焼き込み、複数照明/影、トーンマッピング、完全glTF互換。固定カメラ方向・直接光と近似環境光の限定PBR。CPU/Flutter/GPUテストコード追加。独立計算2000件、sRGB256件、静的接続、既存参照計算、5OS模擬ステージング、Manager試験と差分適用を確認。Rust/Flutter/WGSL実コンパイル、実GPU、実機はSDK不在のため未検証。

## Next00.49 — PBR Image Maps

- Shared editor: standard and per-material ORM (R=AO, G=roughness, B=metallic) images; import separate grayscale/luminance channels into the same RGB map, resampling the incoming channel to existing dimensions. Numeric factors multiply the sampled linear data (white is identity); ORM enables PBR, but scalar values remain unchanged. ORM is independent per slot, with no inheritance; base color and normal maps inherit the standard map if not overridden.
- Per-material normal/bump maps and strengths 0–2; existing document-level normal maps remain compatible. All stored maps count against the existing 2,097,152-pixel / 16 MiB AVSM budget. UV validation, slot deletion/reindexing, history, and geometry transformations preserve valid maps. GLB/glTF/OBJ export with these data maps remains intentionally refused rather than silently dropping them.
- Shared Rust/wgpu mesh pipeline: third data texture binding (ORM), per-material normal override and uniform strength, stable draw order. Unmapped slots use neutral data; shader samples ORM only on lit PBR surfaces. The CPU reference mirrors the mapping; Flutter previews approximate per-corner shading. GPU instance remains 136 bytes; uniform remains 96 bytes; ABI 1 unchanged.
- Corrected an invalid duplicate PBR fragment branch in the 00.48 vertex shader (undefined `in_vertex`/`texel` and wrong return type). Static regression guard checks shader stage scope. No SDK or GPU execution was available; actual shader compilation is not certified.
- Added `Tests/pbr_maps_reference.py`, Flutter `mesh_pbr_maps_test.dart`, Rust data-map tests, and an ignored hardware ORM regression case. Separate image color management, filtering/mipmaps, full glTF PBR texture interchange, and physically based IBL are not implemented.

## Next00.50 — HDR Environment

- Migrates the RGBE input, linear mip levels, lat-long wrap/clamp and roughness-dependent sampling concept from Avalonia `Program.cs::HdrEnvironmentV204`. Shared Flutter importer accepts bounded modern Radiance RGBE RLE (-Y +X, 32 MiB / 4,194,304 input pixels), downsamples to 128×64, caps radiance at 65504 and stores RGBE in AVSM. Original full-resolution source is not retained. No external file paths or process environment variables.
- Per-asset environment strength 0–4 and yaw -180–180; imported environment enables default PBR, and is applied to all lit PBR materials. Old AVSM and legacy/unlit materials retain their existing lighting. Environment lookup reverses camera rotation; texture wrap and polar clamp are shared. AO and existing ambient ratio scale the indirect term. Environment is not drawn as the background.
- Rust builds a 128×128 RGBE atlas with eight linear, solid-angle-weighted box mip levels. wgpu binding 4 samples decoded radiance with bilinear interpolation and blends mip levels. Approximate diffuse at mip 5 and roughness-dependent reflection are added to existing GGX direct light. The existing three unused uniform words carry strength, yaw and presence; instance 136 B, uniform 96 B and ABI 1 are unchanged. Flutter preview uses approximate per-corner lighting and the same map representation. No runtime CPU fallback was introduced.
- Environment data is included in save/restore, mesh edits and geometry history. GLB/glTF/OBJ exports explicitly reject attached HDR environment rather than silently dropping it. HDR background, EXR, true GGX importance-sampled IBL, BRDF LUT, shadows, tone mapping/HDR output and full-resolution reflection remain unimplemented; output is still clamped SDR. Actual GPU and native SDK builds remain to be verified.
- Tests: `Tests/environment_reference.py` (independent numeric checks), Flutter `mesh_environment_test.dart`, Rust HDR atlas/payload tests, and ignored `hardware_hdr_environment` for actual native adapter verification.

## Next00.51 — Optical Materials

- Migrates scalar alpha/transmission/IOR concepts from Avalonia `StudioMeshMaterialsFix64.Material`. Standard and individual face materials accept optional `opacity` 0–1 (default 1), `ior` 1–2.5 (default 1.5) and `transmission` 0–1 (default 0). Existing AVSM defaults preserve the prior rendering path. Shared GUI sliders, geometry history, reset, slot duplication, texture changes and validated JSON roundtrips preserve optical settings. Nondefault optical fields require the new reader.
- Shared GPU raster draws opaque faces first (depth write on), then partially transparent triangles sorted back-to-front by mean projected depth (depth test on, depth write off). Zero-opacity faces are skipped. Transparent blend uses straight source RGB and produces premultiplied RGBA in the 8-bit target; a GPU compute pass restores straight RGB before existing timeline compositing. Existing opaque batches cannot cross a skipped or transparent face. Material bindings are explicitly shared across the two pipelines. Instance 136→148 bytes (three additional floats), uniform 96 bytes, ABI 1. CPU reference implements alpha-over and transparent shared-edge tie handling. Flutter editor approximates visibility by painter ordering and vertex colors; not identical to GPU depth rendering.
- PBR dielectric Fresnel uses F0=((IOR-1)/(IOR+1))². Environment transmission samples the attached HDR image along a Snell-refracted ray, using the existing roughness blur. It is a bounded approximation (only lit PBR, HDR present and nonzero environment strength; total internal reflection falls back to the surface term). It neither traces through geometry nor distorts another timeline asset. It is independent from opacity, uses fixed view direction as in prior PBR, and does not simulate volume absorption or true multi-interface refraction. No RGBA texture alpha, order-independent transparency, alpha mask, or exact sorting for intersecting triangles. 8-bit intermediate alpha can reduce precision at very low opacity.
- GLB/glTF/OBJ optical export explicitly rejects nondefault optical fields to avoid loss. GLTF alpha/transmission import remains unsupported. No OS-specific GUI/adapter or Manager changes.
- Verification: Python independent optics 2000 cases, all existing reference scripts (updated packing sizes), static package checks, 6 mock platform-adapter tests and 8 Manager tests passed. Added Rust and Flutter tests, and extended the ignored real GPU HDR test with transparent-output coverage. No SDK/native/GPU/real device execution here. UI title updated from stale 00.49 to 00.51.

## Next00.52 — Constant Shader Graph
- Migrated the constant subset of Foundation `StudioShaderGraph462`, `Program464` and canvas/layout concepts: RGB, Value, Mix RGB, two-stop smooth Color Ramp, Multiply, Add, Invert. Strict typed links, all-node cycle detection, 32 nodes per material, output sockets for base RGB, metallic, roughness, scalar emission and opacity.
- Common Flutter full-screen graph canvas: move node header, pan/zoom, tap source output then destination input, long-press input to disconnect, add/remove nodes, shared HSV color circle, numeric slider, evaluated swatch, reset from current material and explicit Apply/Cancel.
- Apply writes constant evaluated values into the existing standard or selected slot material (switches it to lit PBR); existing GPU/CPU reference paths consume those values without shader generation or ABI changes. Color mixing is in linear RGB. Existing maps, normals, lighting/camera, AO, IOR and transmission remain intact. One editor history entry per Apply, including standard RGB; standard RGB edits now also use history. Graph edits inside the dialog do not have their own history.
- Optional `shader_graph` AVSM metadata at document root or within a material slot preserves node coordinates, typed links and outputs. Both Flutter parser and Rust loader validate bounded graph shape, types, cycles and range; Rust does not evaluate graph metadata during rendering. Manual material changes override baked values and UI warns if the graph snapshot differs. Reapply to restore graph values; clearing graph retains the current baked material. Existing AVSM without graph remains accepted; prior AVS versions cannot load the new optional metadata.
- OBJ/GLB/glTF export refuses graph metadata until explicitly removed to avoid silent loss. Existing format restrictions still apply after removing it.
- Scope: constant authoring only, not per-pixel GPU node evaluation; no UV/noise/image sampling nodes, texture baking, colored emission, shader code generation, full Blender node parity, independent shader dock or local graph undo/redo. No runtime or compilation certification.

## Next00.53 — Spatial Shader Bake
- Ported the UV U/V and deterministic lattice noise math from Foundation `StudioShaderGraph462.Program464` and adapted `StudioShaderBake465` to Next's existing RGB8 material texture contract. Added a checker scalar node; noise/checker frequency uses the existing node value control.
- Spatial dependencies are allowed in the base color output only; numeric metallic, roughness, emission and opacity outputs must remain constant. Both Dart and Rust reject invalid version, typed links, cycles and spatial scalar outputs. Graph version 1 remains unchanged for constant nodes; version 2 is used only when spatial nodes exist.
- Applying a spatial base color evaluates at UV pixel centers in a 256x256 image, writes top-down sRGB RGB8, sets material tint white, preserves existing UV or unwraps if absent, and replaces the chosen material's own base image. Standard material replacement affects inheriting slots. The dialog explicitly confirms replacement. Existing ORM/normal/optical/environment settings remain; existing texture budget is enforced by AVSM parsing. One existing mesh history entry covers the operation. Removing graph metadata keeps baked image and material values; reapplying overwrites any later texture paint. A constant graph applied later does not automatically remove an existing image.
- UV domain is [0,1]; outside uses existing texture clamping, not procedural repeats. Bake is synchronous CPU authoring work and may be slow on mobile; runtime rendering uses the existing GPU texture pipeline, with no GPU graph interpreter or new shader. No source image node, variable PBR map bake, displacement, export-only UV remap or Blender node equivalence. Export guards remain. No SDK compile or device verification.

## Next00.54 — Image Shader & PBR Bake
- Ported the image sampling and metallic/roughness baking concepts from Foundation `StudioShaderGraph462.Program464.SampleSurface` and `StudioShaderBake465.Bake`. New Image Texture (RGB, sRGB decoded to linear) and Image Data Value (mean of three raw normalized RGB channels, opaque only) nodes sample at existing UV coordinates with nearest/clamp. No alpha node, separate UV vector input or arbitrary shader program execution. Image Texture import flattens alpha on white, as in existing RGB8 import.
- Each image node embeds an immutable source RGB8 snapshot, maximum long edge 256, at most four image nodes per graph; 32 total nodes. File picker uses the common `file_selector` route, existing bounded image decoder with a smaller limit; no external path dependency. Both Rust and Flutter validate graph version 3, image presence/type/size, cycles and typed links. Version 1/2 graphs remain accepted unchanged. All source image pixels count toward the existing 2,097,152-pixel document limit and history budget. Graph-only image metadata does not require UV until a map is produced.
- Spatial metallic and roughness are now legal graph outputs; emission and opacity still require constants. Base color bakes as before at 256×256 with white tint. Metallic goes into ORM B, roughness into G in linear data (no sRGB transfer). The corresponding numeric factors become 1, preventing double multiplication. Existing AO R, unmodified channel(s) and non-spatial material parameters remain; if no prior ORM, untouched channels start at 255. ORM dimensions are at least 256 each and never smaller than the existing map (up to 1024); smaller/nonmatching maps are nearest-resampled. No graph AO socket yet. Selected material only; standard base texture inheritance still applies. Existing UV preserved or auto-unwrapped. Budget preflight rejects oversized bakes atomically.
- Shared GUI confirms map/channel replacement, uses a pure JSON `compute` worker for CPU baking on native Flutter, shows progress while pending, discards stale result if document changed, disables final editor confirmation during the operation, and commits once to existing mesh history. Cancel closes without committing; it does not interrupt an already-running isolate. Clearing graph retains generated textures. Input snapshot is independent of generated image and later manual edits. Static preview warnings detect missing maps and scalar mismatch, not arbitrary pixel edits.
- Existing GPU shaders and ABI 1 unchanged; rendered material still uses existing texture/ORM bindings, not runtime node evaluation. PBR-map glTF/OBJ export guards remain; no Blender node equivalence, spatial emission/alpha, graph AO socket, dynamic GPU graph or full PBR interchange. Actual SDK compilation, native GUI, performance and GPU execution remain unverified here.

## 00.55 — Live Procedural Shader

Port of Foundation `StudioShaderGraph462.Program464` topological evaluation: explicit GPU live mode (graph version 4) for UV U/V, noise, checker, RGB, value, mix, ramp, multiply, add and invert. Existing versions 1–3 retain baked/constant behavior. Validated graph is lowered to a fixed 1040-byte uniform per used material (32 registers, 32-byte instructions). WGSL executes spatial base/metal/rough outputs in fragment stage without image bake; existing textures remain stored, spatial outputs replace only their corresponding values, AO and normal maps stay active. Graph is active only in lit PBR mode. Emission/opacity remain constant, image nodes use existing bake route. No arbitrary source generation. UV required; auto-unwrap when applying, UV removal blocked until live graphs cleared; primitive regeneration clears live graph as well as UV/slots. Material graph does not inherit from standard slot. Flutter editing view samples vertices approximately; integrated GPU preview/export use per-fragment evaluation. Rust CPU reference is not a hidden fallback. Old graph readers reject version 4; use existing bake mode for legacy graph interchange. Performance, SDK compilation, WGSL and actual devices unverified in this environment.

## 00.56 — Live Image Shader

- Extend the existing shared material graph with opt-in version 5 for image-containing live graphs. Versions 1–3 remain baked authoring data; version 4 remains image-free live procedural evaluation. The graph editor supports both bake and live on the same image nodes.
- Compile reachable image nodes into opcodes 11 (sRGB color, decoded to linear) and 12 (raw RGB mean, linear scalar). Each instruction stores original width/height and row offset. One per-material RGBA8 atlas stacks image rows, with no resampling; dimensions at most 256×1024 and allocation at most 1 MiB per active material. The GPU uses a fifth texture binding (binding 6) and clamped nearest sampling with AVSM UV orientation. Existing 1,040-byte instruction program and Core ABI 1 remain unchanged. No image-free graph receives another material's atlas.
- Preserve all source node images, existing base/ORM/normal/HDR maps, previous image budgets, and shared editor/undo/save workflow. Only spatial base, metallic and roughness outputs override corresponding existing values when PBR is active. Emission, AO and opacity are not extended to dynamic node outputs in this release; transparent ordering needs a separate integration. Flutter preview remains vertex-sampled approximation. No new OS-specific GUI or silent CPU fallback. No full PBR interchange or image alpha support added.
- Validation: see Docs/verification.log. Independent references and SDK-free staging/Manager tests only. Rust, Flutter, WGSL and GPU hardware tests are added but not run here; no native build or runtime certification.

## 00.57 — Live Optical Shader

- Extends the validated common graph with version 6: spatial emission strength, alpha and an optional sixth AO output. V1–V5 remain valid with their original constraints. V6 requires a spatial output and is live-only; adding AO uses a dedicated plus/minus control on the material output card. Complete typed links are mandatory. Emission is tinted by base color, not an independent emissive RGB map. AO is a value override for existing indirect PBR lighting, not a geometry occlusion bake.
- Fixed 1056-byte uniform: 32-byte header (count, base, metallic, roughness, emission, alpha, AO and padding) and 32 instructions of 32 bytes each. Unchanged outputs retain the material values/maps. Spatial outputs override corresponding material/map values, with no double multiplication. V6 AO constants use the material AO factor and existing map. Existing V1–V5 and source texture formats, UV requirement, graph limits, Core ABI 1 and platform adapters are retained.
- A face with active PBR spatial alpha is always placed in the existing back-to-front transparent pass, including when the center UV opacity equals zero or one. It is depth-tested against opaque faces and never writes depth in the transparent pass. Existing straight-RGBA conversion and compositor are unchanged. Explicit CPU reference raster uses per-pixel alpha and the same classification; it is not a GPU failure fallback. Flutter editor uses vertex-sampled approximate preview.
- Shared authoring dialog supports V6 live-only drafts, optional AO, preview evaluation and existing document history/save workflow. Source images and existing maps are retained. Clearing graph keeps the sampled scalar material values and stored maps. V6 cannot be baked by the existing image-bake path. No RGBA input support, alpha clipping, order-independent transparency, independent emissive-color texture, screen-space AO, bloom or glTF graph interchange. Actual Rust/Flutter/WGSL compilation, native GPU tests and 5OS device tests were not performed because SDKs are unavailable.

## 00.58 — Displacement Modifier
- Port the shared vertex, area-weighted height/normal algorithm from Foundation `StudioDisplacement468` to the common Flutter editor and Rust mesh load path. This release uses a separate opaque linear RGB height image (not the material graph's color). A single optional `displacement` record contains image, signed strength [-2,2], midpoint [0,1], and enabled. Import and persisted dimensions <=256; image pixels count against the existing aggregate and undo budget.
- Base vertices and faces remain authoritative in AVSM. Auto-unwrap if necessary; UV, palette, material graph and topology survive deformation. Object and render previews use evaluated positions, component edit and picking use the base cage. Enable/disable/remove/apply are common history operations. Explicit Apply replaces base positions and removes the modifier. Replacing the primitive resets the modifier. Reject nonfinite/out-of-range coordinates, undefined vertex normals, flipped/collapsed faces, invalid images or missing UV. External OBJ/glTF export requires explicit Apply/removal, and existing material restrictions still apply.
- Rust validates and evaluates the transient document before existing CPU reference/GPU geometry preparation; no CPU raster fallback was added. Existing GPU instance layout, bindings, shaders and ABI unchanged. This is vertex deformation, not adaptive tessellation, per-pixel relief or a full modifier stack. No graph-driven displacement, automatic subdivision, collision/self-intersection checks, or multi-stage ordering yet. Large triangles limit detail. SDK and device tests remain unexecuted here.
- Verification: 25 independent Python reference scripts including 2,000 planar area-weighted cases, static package checks, six mocked platform tests and eight Manager tests. Added Rust and Flutter execution tests; compilation and actual rendering not verified.

## 00.59 — Topology Modifier Stack
- Ports the ordered evaluation and first-stage apply contract from Foundation `StudioMeshModifiersFix62`, with mirror duplication, constant-offset array, and shared-edge midpoint triangle subdivision (not Catmull–Clark). Up to eight topology records (`kind`, `axis`, `offset`, `count`, `enabled`) follow the optional legacy displacement prefix. The legacy `displacement` record remains readable without migration; its order is fixed in this release. Enable/disable, remove, move up/down, apply first, apply all, and base-cage component editing are shared GUI operations with existing document history. Applying the legacy displacement alone retains the later topology stack.
- Mirror reflects along X/Y/Z around a local-coordinate plane, reuses exactly on-plane source vertices, reverses reflected face winding and its corner UV order, and skips duplicate coplanar triangles. The default new mirror plane is the evaluated minimum X to avoid overlapping a symmetric preset by default. It does not bisect, merge near-plane points, delete interior plane faces or resolve general overlaps. Array repeats along one axis with constant signed spacing (count includes original, 1–8); no relative spacing or object reference. Subdivide splits each triangle into four using a shared midpoint per undirected geometric edge; face-corner UVs are interpolated independently and source face materials are copied. One subdivision stage is one level. Topology stages can be reordered subject to validation.
- Both Flutter and Rust evaluate on transient copies, reject >256 vertices, >512 faces, coordinates outside [-4,4], degenerate triangles, invalid stage parameters, and preserve UV/material metadata. The Rust loader updates its transient geometry/palette/UV before existing GPU preparation. Original source and existing material graphs/textures are retained. OBJ/glTF export requires explicit apply/removal. No ABI, shader, Manager or platform adapter changes. No silent CPU raster fallback. This does not implement smooth subdivision, full Blender mirror/array parity, solidify, bevel, boolean or self-intersection checks.
- Verification: 26 independent Python reference scripts (new topology reference 2,000 cases), static contract checks, six mocked platform tests, eight Manager tests; new Dart/Rust tests authored but SDKs unavailable. No actual Flutter/Rust compile, GPU or device certification.

## 00.60 — Surface Modifiers
- Extends the existing stack in both shared Flutter and Rust with Loop triangle surface subdivision (one level per stage), Laplacian smooth (boundary pinned, strength 0–1, 1–8 iterations), and basic solidify (symmetric normal offsets, thickness 0.01–1, reversed back faces and boundary rims). Based on the Foundation modifier dispatch, but Loop is deliberately not Catmull–Clark because Next retains triangles only.
- Face-corner UV interpolation and material provenance remain intact; rim UVs use a repeated unit rectangle per boundary edge. Reject inconsistent shared-edge winding, non-manifold edges, branching boundary, local reversed/degenerate faces and existing mesh limits. Does not detect all vertex-only nonmanifold cases or self-intersections; solidify requires at least one boundary edge and does not guarantee even thickness at corners.
- Existing format, ABI and adapters unchanged. No bevel, quad Catmull–Clark, or displacement reordering. Native tests added, not executed without SDK. Independent Python references and package/Manager tests are not compilation or runtime certification.

## Next00.61 — DenseMeshBoxBevel
- AVSM input/evaluated geometry limits: 4096 vertices, 8192 triangles (16× previous); no ABI change. OBJ input/output cap 4 MiB; UV/normal entries up to 24576. glTF export uint16 index range remains sufficient (up to 24576 corner vertices); re-import remains limited to 4096 unique imported vertices.
- Port of StudioMeshFix61.BevelBox: exact single-segment chamfer of the canonical outward axis-aligned box. Uniform face material retained; reject UV, mixed slots, other triangulations, nonbox shapes, and width reaching half shortest edge. 24 vertices, 44 triangles. No general edge bevel or Boolean operation. Flutter and Rust evaluate the same modifier; source unchanged until apply.
- Geometry history budget, cached per-frame depth/projected positions, used-slot precomputation. Increased limits are not measured throughput; editor and GPU still use triangle-oriented drawing. General bevel, Boolean, UV mapping of bevel, high-density performance and real SDK/device checks remain open.


### 00.62 — Box boolean and bevel side provenance
- Port the coordinate-partition method from `StudioMeshBooleanFix63`: union, difference, intersection of a canonical outward axis-aligned box and a local cubic operand. The operand is centered relative to the base, offset on one axis, with edge length `count / 2` (0.5–4). Uniform material, no UV; reject empty, near-coincident planes, out-of-bounds and non-manifold output. Not a scene-object or arbitrary-mesh Boolean.
- Existing one-segment box bevel supports distinct materials on the six planar sides and affine per-side UV. Each newly created edge/corner chamfer inherits the lowest-axis incident side's material and projected UV. Reject conflicting triangle materials or non-affine UV within a side; keep inter-side seams. Existing untextured single-material box geometry and ABI are unchanged. Legacy bevel count remains ignored, not interpreted as segments.
- Common Flutter controls and Rust evaluation, existing non-destructive stack / save / apply / undo wiring. Arbitrary edges, multi-segment bevel, arbitrary CSG, and real SDK/GPU/device validation remain open.

### 00.63 — Rounded box bevel
- New `bevel_round_box` modifier: 1–8 segments, same width range and canonical axis-aligned input as `bevel_box`. Shared normalized octant lattice, edge strips, six original planar sides; side UV/material provenance retained. A segment is one lattice interval, not uniform angular spacing. `bevel_box` remains the single-segment chamfer regardless of its saved count; the old vertex and face ordering is retained. No arbitrary-edge selection or general mesh bevel.
- Fix the Rust bevel UV projection axis variables (previously shadowed by basis vectors). Shared Flutter controls, Rust stage dispatch, existing non-destructive stack, history and AVSM persistence. Very small generated faces may be rejected by existing degeneracy guard. No ABI/Manager/OS adapter change.
- 96 independent reference meshes (12 boxes × 8 segment counts), 30 reference scripts, static package checks, six mocked adapter tests and eight Manager tests completed; native unit test sources added, not executed. Rust/Dart/Flutter/WGSL toolchains unavailable; no actual GPU/device validation.

### 00.64 — Topology reduction
- Port the deterministic distance clustering of `StudioMeshFix55.MergeDistance489` and center merge into shared selected-vertex editing (vertex/edge/face modes). New non-destructive `weld_distance` stage uses all vertices. Distance 0.0001–1 local units; lowest original index represents a transitive group at its centroid. Preserve surviving triangle material and exact per-corner UV; remove collapsed triangles, retain unrelated loose vertices. Reject empty, duplicate, reversed, degenerate or non-manifold output including disconnected vertex fans. No global self-intersection test.
- New `decimate` stage contracts shortest eligible interior edges to their midpoints, in a deterministic batch of at most 16–128 contractions. Protect boundary/non-manifold-edge vertices, material discontinuities and distinct corner UVs; verify common-neighbor link, face winding and duplicate triangles, avoid overlapping changed endpoints and adjacent endpoints. Continuous UVs interpolate at the midpoint. Final output has edge/fan checks. No fixed reduction ratio, QEM, global optimality, or guarantee of reaching the budget. If there are no safe candidates, retain input. Multiple stages can be stacked, saved, applied or undone. Existing format, GPU ABI and OS adapters unchanged.
- 500 seam-weld reference meshes, 508 individual short-edge contraction reference cases, 31 reference scripts, static checks, six mocked adapter and eight Manager tests passed. Rust/Dart/Flutter native tests included but SDK unavailable; no native compilation, actual GPU, mobile responsiveness or device validation.

### Next00.65 — Plane Cut & Boundary Editing
Port of Avalonia `StudioMeshFix55.Bisect489`, `BisectFill490`, `Fill479` and `SweepEdges479` to the shared Flutter mesh editor. The commands commit existing AVSM schema-2 geometry through the same history/serialization path; Rust renderer, ABI and platform adapters are unchanged. XYZ local plane, offset, keep both/positive/negative; optional single convex planar cap for closed input only. Intersection positions are shared across incident faces, corner UVs interpolate independently; new caps use selected material and planar UVs when source has UVs. Delete selected faces, select boundary edges, fill one convex planar boundary, extrude selected boundary edges ±0.25 along XYZ (source face materials, new per-quad UVs). Collinear cut points are retained with center fan caps. Duplicate faces, inconsistent winding, non-manifold edges/fans, degenerate output and invalid limits are rejected for generated surfaces. Face deletion intentionally permits open geometry. No general self-intersection solver, arbitrary knife, multiple/concave hole caps, or bridge between loops. Coplanar centroid check is not a full collision check. Native Dart/Flutter/Rust compilation and device execution remain unverified.

### Next00.66 — Inset, Bridge & Edge Editing
Port `StudioMeshFix55.Inset446` and `RotateEdge479` to the shared triangle editor. Inset the explicitly selected, connected strictly convex planar patch by a constant local-space width; reject interior vertices, holes, collapsed regions, mixed material or non-affine/seamed UV within the patch. Retain outside material and corner UV, map new ring and inset corners using the existing affine chart. Rotate a shared diagonal of a coplanar convex quadrilateral with the same material and continuous affine UV; reject an already-existing opposite diagonal. Split any selected edge subset at shared midpoints, triangulating incident faces for all 1/2/3 split-edge cases with independent corner UV interpolation and source face materials. Bridge two closed, convex, planar, equally sized loops whose vertices correspond under perpendicular translation with compatible winding; generate side triangles, selected material and perimeter-distance strip UV (if UV exists). No free-form bridge, unequal loops, twist, general collision/self-intersection solver, or automatic loop-cut selection. These are committed geometry operations through the existing GUI history path, not new modifier stages. Existing AVSM schema, GPU core/ABI and adapters unchanged. Native compilation and device tests not run.

### Next00.67 — Logical Faces & Ring Cut
Port the conservative quad recovery and opposite-edge traversal concepts of Avalonia `StudioQuadRing448` and the logical polygon boundary concept of `StudioPolygon456`. The optional shared editor logical view recovers mutually unique convex planar quad pairs, or maximal coplanar convex N-gon regions without interior vertices/holes (3–64 triangles, one material and affine UV); ambiguity remains triangles. Hide internal diagonals in logical edge/face picking and display; expand a face hit to its inferred group, and extrude a selected convex planar region with shared new boundary vertices, original cap UV and material, and new side UVs. Select a closed boundary loop from one edge, or an opposite-edge ring through recovered quads. Loop cut supports 1–8 cuts and slide (-0.8..0.8 in GUI); root direction is deterministic from the lowest ring edge index. Require every incident face on a cut edge to participate, reject inconsistent direction and non-manifold topology, and preserve material and affine UV per quad. Existing AVSM triangle schema, Rust core, ABI and adapters unchanged. Logical grouping is derived at edit time, not persisted; after topology edits or deformation, a new recovery can differ and repeated cuts on ambiguous strips may be rejected. No explicit join/triangulate group metadata, concave N-gon support, arbitrary vertex-valence edge-loop traversal, Catmull–Clark or full self-intersection solver. Native compile and device tests unavailable.

### Next00.68 — Persistent Faces & Slide
Port explicit membership from Avalonia `StudioPolygon456` and real-rail vertex/edge slide from `StudioMeshEditing480.SlideRails492`, `SlideVertex492` and `SlideEdges491`. Optional `logical_faces` is a complete partition of the triangle indices (including singleton groups, 1–64 triangles per group), accepted by both Flutter and Rust after structural validation. It is saved in AVSM; old schema 1/2 without the field retains inference. The explicit grouping survives coordinate/UV/material/transform changes and Undo/Redo; nonplanar, nonconvex, discontinuous UV/material patches display as triangles until compatible again. Freeze, join, triangulate and return-to-inference controls are available in logical mode. Ring cuts persist each new quad and remap other groups; region extrusion persists the cap and side groups. Other topology-changing operations without explicit provenance clear the metadata and report this on the editor transaction. OBJ/GLB/glTF export requires returning to inference because the explicit grouping is not supported by the current exporters. Vertex slide follows a stationary adjacent visible edge; selected interior quad edges slide simultaneously on actual adjacent rails, with consistent signed direction, rejection of branching/conflicting rails and flipped/degenerate triangles. Corner UVs and material assignments remain unchanged (not UV-corrected slide). No even-distance/flip option, arbitrary nonplanar quad editing, Catmull–Clark evaluation, complete group remapping for all legacy topology changes, or self-intersection solver. All OS adapters, GPU shader and ABI 1 unchanged.

### Next00.69 — Catmull–Clark
In the 3D editor, enable logical-face display and choose **論理面を保存**, then add **Catmull–Clark サブディビジョン** to the modifier stack. 1–4 levels (subject to the existing 4096 vertex / 8192 triangle limits). At 0 shape retention, standard Catmull–Clark face points, interior edge points, vertex averaging and open-boundary rules are used; at 1, original vertices are retained and edges use midpoints. Intermediate values blend these rules uniformly. This is not individual edge/vertex crease or OpenSubdiv semi-sharp decay. The explicit triangle partition drives both Dart and Rust (including nonplanar generated quads), and each new quad is saved as a pair when applied. Logical-face UI can still show nonplanar groups as triangles. Per-polygon corner UVs are interpolated independently; material or UV discontinuities *inside* a logical polygon are rejected. Across logical boundaries seams remain. Non-manifold/branching vertex fans and degenerate output are rejected. Full self-intersection/concave-polygon quality validation is not implemented. A topology-changing earlier stage which clears groups requires applying that stage and saving groups again. No ABI change. Based on legacy `StudioMeshEditing480.SubdivisionSurface494`; per-element crease weights and their propagation remain pending. Native builds and runtime unverified here.

### Next00.70 — Individual Crease & Bevel Weight Attributes
Based on Avalonia `StudioMeshEditing480.SetCreases494`, `SubdivisionSurface494`, `SetBevelWeights495`, `SetVertexBevelWeights496`, and `SimilarAttribute493`. Save logical faces, enter vertex or edge edit mode, then open **クリース・ベベルウェイト**. Set/clear a 0–1 value on selected elements, inspect a single selection, or select elements sharing its attribute value (tolerance 1e-6). Missing weights are zero; sparse positive `mesh_weights` rows use canonical edge endpoints or vertex indices. Strict Dart/Rust validation rejects duplicate, out-of-range, internal-diagonal and missing-partition attributes. Catmull–Clark uses the two largest incident edge weights for a crease rule and the third for corner retention; explicit vertex weight and global retention blend afterward. Boundary edges are implicitly sharp, matching the previous open-boundary rule. Each marked parent edge passes its weight to both children, original vertex weights persist, and new vertices have zero explicit weights. Bevel weights are metadata only, not consumed by the existing box bevel operators. Attributes do not decay with subdivision level. Unsupported topology-changing operations/modifiers reject marked meshes until attributes are cleared, rather than silently moving/dropping marks. Explicit logical groups remain required; resetting primitive replaces geometry and its attributes. AVSM stores attributes; OBJ/GLB/glTF cannot export these attributes. Native build and device verification remain pending. Core ABI and OS adapters unchanged.

### Next00.71 — Selected Convex Bevel
The shared Flutter editor now has **選択ベベル（凸多面体）** in vertex/edge modes, inspired by Avalonia `StudioMeshBevel450.Cut`, `Limited495` and `Creases`. Save logical faces, select vertex or logical edge indices, choose perpendicular cut depth (0.001–1), then apply directly or multiply depth by each selected element's positive bevel weight. Angle selection compares the two incident normals, excluding hidden triangulation diagonals and non-interior edges. The implementation uses supporting half-plane clipping, not a full arbitrary-edge offset strip solver. Requires a consistently wound closed convex polyhedron, planar strictly convex saved logical polygons, one material and affine UV within each polygon; cuts must remove only their intended original vertices, may not share removed endpoints, contact or cross earlier cuts, and may not exceed mesh/inspection budgets (64 selected elements, 2 million vertex × polygon convexity checks, 4096 vertices, 8192 triangles). Retain face-local interpolated corner UVs and material; the new cap uses the selected material and planar UV if UV already exists. Persist logical polygon membership, consume only the bevel attributes of the actual targets, remap unaffected attributes; reject any other attribute touching a removed vertex instead of silently dropping it. Uses the existing undo transaction and AVSM geometry path, no new core ABI or OS-specific code. One segment, no concave/general edge bevel or weighted modifier; angle selection can select adjacent edges which must be reduced to a disjoint subset before applying. Existing box bevels remain unchanged. Native build and device verification not performed.

### Next00.72 — Connected Segment Bevel
Extends 00.71's committed convex bevel in the common Flutter editor. Edge selections can now share endpoints; clipping retains on-plane vertex IDs and cancels paired internal rim edges before building each new cap. A selected logical edge generates 1–8 tangent support planes at equal angular intervals between its incident normals; the width remains perpendicular depth of the continuous bisector tangent, weighted by its bevel attribute when enabled (for even counts the bisector itself is not sampled). Vertex bevel stays one segment. Overlapping generated caps are trimmed by subsequent planes; this is a convex half-space approximation, not Blender's offset-strip or spherical vertex-junction algorithm. Redundant planes do not generate duplicate faces. Retained face UVs interpolate locally, cap UVs use the selected material and planar projection, and unaffected weights are remapped; other attributes touching removed original vertices are rejected. The existing closed convex mesh, saved planar strictly convex logical polygons, per-polygon affine UV and material requirements remain. Cut planes must not remove unintended original vertices. Safety limits: 64 selected elements, 256 clipping planes, 200,000 initial group × plane pairs, 8,192 temporary vertices, 4,096 final vertices, 8,192 final triangles and 64 triangles per logical group. Very small/degenerate faces, nonmanifold results or unsupported fan triangulation are rejected. Non-destructive weighted bevel modifier, general concave bevel, vertex-junction rounding and individual vertex multisegment bevel remain unimplemented. No format/ABI/OS adapter change.

### Next00.73 — Non-destructive convex bevel

Save logical faces on a closed convex mesh, then add **ベベル（凸多面体）** in the common modifier stack. Axis field encodes target mode (0 all non-coplanar logical edges, 1 normal angle >30°, 2 positive edge bevel weights). Offset is perpendicular cutting depth 0.001–1, count is 1–8 tangent planes per edge. New caps use default material slot 0 and planar UVs when UVs exist. Empty selection is identity. Flutter and Rust evaluate the same clipping order, preserve face-local affine UV/material and the resulting logical groups; affected unsupported attributes reject rather than corrupt. Evaluated consumed bevel weights do not change saved authoring weights unless Apply is committed. Existing committed bevel and box modifiers retain semantics. Requires convex planar logical patches with compatible material/UV; no general concave bevel, vertex modifier, adjustable angle threshold, spherical junction, or arbitrary cap material selection in this modifier. Existing 64 edge/256 plane and geometry capacity limits apply. Native compile, performance, device tests not verified.


### Next00.74 — Curve tube and circular bend

Shared 3D editor **カーブから3D形状** opens a preview dialog for four XYZ controls, a cubic Bézier / positive-weight rational cubic (single clamped NURBS span) / polyline, 2–32 subdivisions (per segment for polyline), 3–24 section sides, radius 0.01–0.5, taper 0.1–2, aspect 0.25–2, and optional end caps. Following legacy `StudioMeshFix54.CurvePath508` / `EvaluateCurveGeometry508`, sampled chords define a shortest-arc transported section frame, with arc-length side UVs, seam corner duplication only in UVs, separate cap UV regions, shared geometry indices and logical groups. Existing face material palette is reused; append preserves prior geometry, logical groups (or explicit singleton triangles), weights and existing UV (auto unwrap if absent). Replace is explicitly chosen and rejects existing weights; active modifiers must be applied/cleared. Confirm commits ordinary AVSM mesh, with existing Undo and native rendering. Controls are not persistent. No closed/multiple splines, editable wire objects, general knot-vector NURBS or arbitrary profile/self-intersection solver. Local fold, area and coordinate/count limits reject invalid output.

**円弧カーブ変形** adds `curve_bend` to the existing non-destructive stack in Flutter and Rust: local X→Y, Y→Z or Z→X, signed curvature -0.5…0.5 rad/unit, count fixed 1, angle |k*s| ≤ π/3, radial Jacobian >0.05. Zero is identity, disabled validates settings only. Vertex/face indices, face-corner UVs, slots, logical membership and weights are retained; transformed coordinates and face reversal/degeneracy are checked. This is a circular bend, not deformation along a user-defined spline. No auto subdivision. AVSM adds a new modifier enum value but the five-field modifier format and ABI 1 are unchanged. No native compile/device claims.

### Next00.75 — Persistent curve splines

Extends the shared **カーブから3D形状** dialog into **カーブ再編集**. AVSM now optionally stores `curve_recipe`: one to four independent spline specifications, each with four controls, kind, resolution, cross-section sides, radius/aspect/taper, caps, closed flag, material slot, and four positive rational weights, radius multipliers (0.1–2) and tilt angles (-180…180 degrees). Bézier/rational profiles are interpolated using the position basis; polyline profiles use piecewise linear interpolation. Only four-point polyline splines can be closed; closed splines use no caps and unit taper, a shared first/last ring, a UV seam at normalized arc length 1, and distributed residual frame rotation to close the transported orientation. A rectangular loop preset is available. The editor previews and regenerates the entire recipe and commits the result as one existing history transaction. Aggregate 4096 vertices/8192 triangles are checked before generation; existing local fold/degenerate/range guards still apply. Each spline is disconnected, not joined or welded; global self-intersection detection remains absent.

The persisted indexed mesh remains authoritative for rendering. Rust validates the recipe structure, ranges, total baked vertex/face counts and contiguous per-spline material assignments, then renders the existing indexed mesh (does not re-evaluate or compare all recipe coordinates). Older AVSM without the optional key continues to parse. Applying geometry edits/modifiers, manually editing UV, weights or logical groups, or changing face assignments/removing a material slot clears recipe metadata rather than storing stale controls; undo can recover it. Material property edits, transforms and non-destructive modifier configuration preserve the base recipe. Re-edit requires clearing/applying modifiers; appending splines to an arbitrary existing mesh commits ordinary mesh only. OBJ/GLB/glTF export requires explicit recipe conversion and existing logical-group/attribute restrictions. No standalone wire-curve asset, general closed Bézier/NURBS, knot editor, arbitrary section or arbitrary path deformation. ABI 1 and OS adapters unchanged. Native compile/GPU/device testing not verified.

### Next00.76 — Curve Profile & Trim
- Reopen the existing curve/spline dialog to edit per-spline direction, normalized sampled arc-length start/end, and a custom convex CCW section (3–24 points, local XY ±2). Trim retains internal sample points and interpolates endpoint radius/tilt. Reverse changes traversal and frame direction before trim; it does not promise identical asymmetric geometry or taper orientation. Closed paths only support full-range evaluation.
- Custom section vertices are independently editable with a local 2D section preview; changing side count regenerates a regular profile. Side UVs use the aspect-scaled perimeter, cap UVs use normalized profile coordinates. Strictly convex polygons permit fan cap triangulation; concave/open profiles and global intersection checks remain unsupported.
- Optional `trim_start`, `trim_end`, `reverse`, `section` fields in `curve_recipe` default to the previous settings if absent. Rust checks profile validity and trimmed ring/face counts; committed geometry remains authoritative, not a live Rust spline evaluator. No Core ABI or adapter changes.

### Next00.77 — Concave/Open Profile & Taper
- Shared curve editor supports a simple CCW concave section (3–24 points), or an open non-self-intersecting section (2–24 points, no caps). Duplicate points, crossing edges, closed collinear corners and open backtracking are rejected. Ear clipping creates concave cap triangles; the original convex fan and grouping are preserved. Concave caps retain individual triangular groups. Open sections generate only consecutive side edges, with UV U along the aspect-scaled open length (no closing edge). No thickness or double-sided material override is implied.
- Optional `taper_profile` stores 2–16 ordered (normalized retained arc length, multiplier) points with X endpoints 0 and 1 and Y 0.1–2. Piecewise linear factors multiply the existing radius, point radius and linear taper. Closed paths require matching profile end values; GUI links those endpoint edits. This is sampled after trim, with no new path samples inserted at taper knots. Section preview and taper graph use common Flutter GUI; point count changes resample/reset the respective profile. Optional `section_open` defaults false and missing taper defaults to 1. Rust validates recipe/profile/ranges and baked counts; does not regenerate geometry. No arbitrary external profile/taper linkage, holes, multi-contour section, general self-intersection validation, Core ABI or adapter change.

### Next00.78 — Hollow curve profile
- In the shared curve editor, enable 中空断面（内外2輪郭） and set 内周倍率 (0.05–0.95). Each ring has outer and concentric homothetic inner contours; custom simple CCW contours must contain the origin strictly in their kernel. Outer and inner side faces have opposite winding and separate U bands; capped ends have an annulus rather than a filled hole. The same radius, taper, tilt and frame apply to both contours. Closed paths have no end caps. The inner contour is derived, not independently editable; arbitrary multiple holes/contour hierarchies remain unsupported.
- Optional `hole_scale` in each curve recipe defaults to zero. Flutter generates the baked mesh, Rust validates profile restrictions and expected baked vertex/triangle counts. Old solid-profile generation remains unchanged. The existing aggregate 4096 vertex / 8192 triangle limit applies. No general global self-intersection test or native curve regeneration. Core ABI 1 and OS adapters unchanged.

### Next00.79 — Multi-hole curve profiles

`curve_recipe[].section_holes` optionally stores 1–3 independent CCW closed inner contours (3–24 points each, outer + holes at most 64 points). The previous `hole_scale` path is unchanged and mutually exclusive with explicit holes. The common curve dialog can add/remove/select holes, regularize their point count, and edit XY coordinates. Strict containment, crossing/touching and nested-hole rejection are shared with the native recipe validator. For caps, the Flutter authoring evaluator builds a bounded planar graph of visible noncrossing diagonals and walks oriented faces; it checks triangle count, winding and boundary incidence before emitting triangles with existing ring IDs. Inner walls reverse winding; each contour receives its own U interval. The Rust core validates metadata and baked counts/materials and renders the existing committed geometry, not a second procedural sweep. This supports one solid outer contour with up to three holes, not disjoint solids, nested islands, or open multi-contour profiles. Full sweep self-intersection detection, native compile and physical device tests remain outstanding. No Manager or ABI change.

### Next00.80 — Curve contour hierarchy
- Explicit opt-in `section_hierarchy` in each curve recipe; stored closed CCW contours keep their original order. The existing `section_holes` array stores up to three additional contours in this mode, including independent exteriors and nested islands. Old recipes without the flag retain the single-outer/holes contract and original generation order.
- Containment depth parity defines solid (even) and void (odd), independent of contour ordering. Reject touching/crossing contours. Maximum four closed contours, 3–24 points each, 64 points total. Cap each even-depth region with only its immediate odd-depth children, remapping triangle indices to the shared profile vertices. Reverse odd-depth wall winding and retain existing per-contour UV partition, taper, tilt and spline material.
- Shared editor offers a hierarchy switch, depth/type labels, depth-targeted insertion (exterior/hole/island/island hole), existing per-point edits and deletion. Insertion searches a bounded grid and may fail for tight layouts; removal can change containment of remaining contours. Invalid edits are rejected. Rust validates parity and baked face/vertex/material counts. Baked geometry remains authoritative; no native curve regeneration, mixed open/closed contours or global swept self-intersection check.
- SDK-free reference: 200 shuffled four-contour layouts, 400 capped/uncapped sweeps; signed area, analytic volume, face orientation, boundary, Euler and three invalid layouts. Flutter/Rust implementation tests included but not executed without SDKs.

### Next00.81 — Multi-span NURBS
Open clamped NURBS with 2–16 controls, degree 1–5 (less than control count), strictly increasing interior knots in normalized [0,1], rational position/radius/tilt and sampling per span. Set all weights to one for B-splines. Control count/degree changes reset uniform knots and change shape; not exact knot insertion. Existing four-point curve modes unchanged. Saved recipe and baked mesh, native count validation uses de Boor for trimmed NURBS. No periodic NURBS or repeated internal knots. Existing geometry limits apply.

### Next00.82 — Periodic NURBS & knot insertion
- Closed uniform periodic rational B-splines use 3–16 controls, degree 1–5 (less than control count), implicitly wrap the first degree controls, and generate `controlCount * resolution` unique rings. The explicit canonical normalized periodic knot vector has `controlCount + 2 * degree + 1` entries. Existing closed-loop frame correction and seam topology are reused. The common editor includes a periodic switch and loop preset; closed curves still disallow partial trim and caps. Arbitrary periodic knots are not supported.
- Open clamped NURBS can insert one distinct internal knot at a selected normalized parameter, up to 16 controls. Homogeneous position, radius, tilt and weight interpolation preserves the continuous rational functions to floating-point tolerance; sampled geometry and arc-length trimming may change. Existing control deletion, insertion and degree changes still reset knots and can change shape. No repeated internal knots, exact removal or periodic insertion.
- Rust validates canonical periodic vectors and baked counts/materials; it does not regenerate the full curve mesh. 300 independent periodic layouts (21,292 basis comparisons) and 300 insertion layouts (12,600 comparisons), static checks and packaging tests passed; native/Flutter builds and implementation unit tests were not run (SDK unavailable).

### Next00.83 — Curve path deformation
- New `curve_path` modifier fits the input local X/Y/Z extent to an open sampled path by normalized arc length, with rotation-minimizing frames, independent transverse scale 0.05–2, and unchanged topology, UV, face material and crease/bevel indices. 2–513 local XYZ samples, each within ±4; count fixed to 1. Stack evaluation in Flutter and Rust; array/subdivision can precede the modifier. No automatic remeshing, global intersection detection, closed path fit or exact Blender Curve modifier semantics.
- Common editor path dialog: preview, individual sampled point coordinates, midpoint insertion/deletion, reverse, S preset, AVSM import and project asset selection. Open Bézier/rational/poly/NURBS spline samples respect trim/reverse; they are copied in local coordinates, not live object references, and radius/tilt are not used as deformation attributes. Base remains unchanged until Apply. Invalid path, excessive transverse bounds, flipped/degenerate triangles and coordinate overflow rejected; checks are local approximations, not a guarantee of globally injective mapping.
- SDK-free tests: 300 affine layouts (1,500 vertex comparisons), 300 spatial path/frame layouts, two invalid paths; 50 independent Python reference scripts, 63 Python syntax checks, static integration checks, six mocked adapters, eight Manager tests. Actual Flutter/Rust compilation, unit tests, GPU and device execution not run (SDK unavailable).

### Next00.84-CurveProfileCapture
- カーブ編集の「素材から断面取得」「素材からテーパー取得」で、素材プール／外部AVSMの保存スプラインを選択。ローカルXY経路をサンプリングし、トリム・方向反転を反映。直線上の中間サンプルだけを除去。閉輪郭を反時計回りに揃え、複数閉スプラインを既存の階層断面へ取り込む。開断面は端面なし。
- テーパーは開曲線のXを0～1へ正規化、Yを倍率0.1～2として取得。非単調・非平面・交差・容量超過は拒否。断面最大24点/輪郭・4輪郭/64点、テーパー最大16点。点数超過時は元素材の解像度を下げる。
- 既存のcurve_recipeへスナップショットを保存。全スプラインの再生成後に反映し、素材の自動追従・外部参照ID・Rust再生成は追加しない。元AVSM、ABI、Manager、Foundation、OSアダプターは変更なし。

### Next00.85-PlanarPolylineKnife
- 面編集で単一の凸平面（境界最大32点、内部頂点なし、単一材質、連続アフィンUV、完全な論理面選択）を選び「面内ナイフ」を開く。異なる境界辺上の始終点をスライダーで指定し、2Dプレビューをタップして最大8折れ点を追加。直線／単純折れ線で面を二分する確定編集。面内点が直線上に重なる場合、自己交差、退化、非多様体、容量超過を拒否。
- 耳切り法で両領域を三角形化。隣接三角形へ同じ分割頂点を挿入し、材質、面別UV（シーム含む）、既存論理面の所属、未変更頂点属性を継承。分割辺のクリース・ベベルウェイトを子辺へ継承。消失する属性があれば検証で拒否。新しい切断線は論理面境界。凹形状や一直線上の境界点を持つ論理面は保存されても既存表示が三角面へフォールバックする。
- 既存AVSM・Undo/Redo・確定メッシュ描画経路を再利用。モディファイアが残る場合は不可、カーブ設定は通常メッシュへの確定時に解除（Undoで復元可能）。複数面横断、非平面切断、画面投影ナイフ、曲線スプライン切断、任意UV継承は未対応。ABI、Manager、Foundation、OSアダプター変更なし。

## 00.86 — Connected Face Knife
- 論理面の複数選択から、共有辺で連続した分岐・閉路のない2～16面を自動整列する「連続面ナイフ」を追加。各面は凸平面、32境界頂点以下、面内のアフィンUV・材質連続が必要。端の境界辺と各共有辺の位置を指定し、面ごとの直線区間を連結する。非共面の隣接面も対象。
- 単一面ナイフと共有切断処理を共通化。元メッシュの辺キーと向きで切断位置を正規化し、共有頂点を一度だけ追加。未選択隣接面も分割し、面ごとのUV・材質・辺ウェイトを保持。全体を一回の編集として確定し、失敗時は変更しない。
- 保存済み論理面の表示・選択で、単一の単純平面境界を持つ凹面および直線上の分割頂点を許容。面積・面方向・平面性・UV・材質・境界検査を維持。従来の凸面自動推定と凸面専用編集の制限は変更しない。
- 複数面ナイフは面内直線の連続のみ。分岐・閉路、同じ面を再訪する経路、凹面への再切断、3Dビューでの自由ストローク、頂点スナップは未実装。Rust描画・AVSM形式・ABI・Manager変更なし。SDKなしのため実コンパイル・実機未検証。

### Next00.87 — Viewport Knife
The common mesh editor's face mode now opens a dedicated orthographic 3D knife preview. Select a complete convex planar logical face or a simple connected 2–16 face chain. Tap eligible boundary/shared edges (12 logical pixel radius, optional exact midpoint); single-face mode also accepts up to eight interior points via front triangle barycentric picking. Drag to orbit or pan, zoom, reverse a chain before starting, undo points, or clear the route. Picking uses the existing object and camera transforms and maximum interpolated depth over all projected triangles, including unselected geometry. The overlay is intentionally x-ray; transparent faces also block picks. A fully validated cut is committed once via the existing mesh edit history; cancel leaves the source unchanged. Existing numerical knife dialogs, geometry/UV/material/weight split code, AVSM schema and Rust ABI are unchanged. No vertex snapping, freehand stroke tracing, concave cutting, branch/cycle routes or perspective picking. Native runtime/device tests pending.

## 00.88 — Convex Mesh Boolean

- 共通3Dメッシュ編集の「凸多面体ブーリアン」から、基本形状・素材プール・AVSMのローカル形状を演算素材に取得。XYZ移動、均等倍率、Z回転、和・差・積を選択し、「結果を計算」→プレビュー→確定。既存直方体モディファイアは維持。非破壊モディファイアではなく確定編集（Undo/Redo）。
- 各入力は閉じた外向き凸多面体、128頂点・128三角面以内、モディファイア・クリース／ウェイトなし。支持平面による三角面分割、双方の境界片選別、差の演算側面方向反転、共有辺上の全切断点を挿入、耳切り三角形化、閉じた多様体・体積・容量の検証。結果は凹形状・複数成分・空洞を持てるが、次の演算への入力は凸形状に限定。共面支持平面、空結果、退化、非多様体接触は拒否。
- 元メッシュの各三角面の材質と角UVを補間して保持。演算側由来の面は選択材質、元メッシュにUVがある場合は演算形状の自動UVを使用。演算素材自身の材質・UV・オブジェクト変換は移植しない。元素材ファイルは変更しない。明示計算と確定の間に設定を変更すると候補を破棄。共通AVSMと描画経路を利用、Core ABI・Manager・OSアダプター変更なし。
- Python形状モデル420件、55参照スクリプト、68 Python AST、静的接続、6模擬アダプター、8 Managerテストを実行。新規FlutterテストはSDK不在で未実行。GPU/実機未検証。

## 00.89 — Non-Destructive Mesh Boolean

- モディファイアスタックの「+ 非破壊凸多面体ブーリアン」から基本形状・素材プール・AVSMを選び、00.88と同じXYZ移動、倍率、Z回転で計算・確認して追加。元の形状は保持。保存後も和・差・積の切替、有効／無効、削除、順序変更、先頭／全適用を利用できる（前後の段が評価可能な場合のみ）。
- `mesh_boolean` は `axis` が演算種別（0/1/2 = 和/差/積）、`offset=0`、`count=1`、`operand` は変換済みローカル頂点・三角面・自動UV・対象側の材質番号。元ファイル参照は不要。既存の直方体モディファイア形式は変更しない。演算素材の変換変更は段を追加し直す。材質番号のずれを防ぐため、この段が存在する間の材質削除は拒否する。
- Flutterの評価とRust Coreに支持平面による分割・共有辺再構築・耳切り・UV補間・論理面グループの処理を実装。無効時も演算素材の保存形式・範囲・閉凸形状を検査する。両入力128頂点/三角面以内、重み付き、共面支持平面、空結果、凹入力、退化・非多様体は拒否。結果の凹形状は描画できるが次の凸演算の入力にできない場合がある。ライブ参照、元素材のUV/材質転送、ライブ変換編集は未実装。ABI/Manager/OSアダプターは変更なし。
- 180件の独立Python参照（保存ラウンドトリップ・耳切り・体積・UV・材質・閉じた辺接続・元データ非変更）、56参照スクリプト、69 Python AST、静的接続、6模擬アダプター、8 Managerテストが正常終了。Flutter/Rust単体テスト追加、SDK不在で実行・実コンパイル未確認、GPU/実機未検証。

### Next00.90 — Directional Shadow Map

レンダー カメラ・照明の「方向光の影」を有効にすると、評価済み同一AVSMメッシュの不透明三角面を光源方向から512×512のDepth32Floatに描画し、最終描画で3×3 PCFを使用して直接光のみ減衰する。PBRの環境光、自己発光、環境透過、照明なしは変更しない。透視投影では光源座標を逆深度で補正する。影の強さ0～1（旧素材は0）、バイアス0.005～0.5（初期0.08、モデル単位）をrenderに保存する。GPUパスは既存の不透明描画範囲を再利用し、透明・動的アルファは投影から除外する。CPU参照も512のマップとPCF、Flutterレンダープレビューは256のマップを面中心で1サンプルする近似。影設定をオフにすると従来の直接光評価に戻る。Core ABI 1・既存インスタンス148バイト・材質uniform96バイトは維持、GPU内部のみ16バイト影uniformと深度テクスチャを追加。複数AVSM間の投影、点光源、スポット光源、透明影、物理的な面光源の半影、影のカスケード、傾き依存のバイアス、GLB/glTFの影設定書き出しは未実装。固定光源投影範囲±12。実機GPU/WGSLとRust/Flutterビルドは未検証。

### Next00.91 — Split-sum IBL
Replaces the old directional box-mip approximation for PBR HDR lighting with cosine-weighted diffuse irradiance (E/pi), six GGX importance-sampled roughness bands plus the original mirror level, and a shared 64x64 split-sum BRDF LUT (two UNORM16 channels packed in RGBA8). The 128x416 atlas preserves the existing box mips for transmission. RGBE AVSM schema, material/lighting settings, GPU bind group, shadow attenuation of direct lighting and no-HDR shading stay unchanged. A bounded one-entry atlas cache in Rust and Dart avoids repeating the convolution for unchanged environments; GPU uploads and native buffer copies still occur. First-time convolution is synchronous; performance not measured. Source HDR remains 128x64, GGX bands 64x32 with 64 samples, diffuse 32x16 with 128 samples, source mip approximated at finite sample counts. View vector is the existing camera-forward approximation. Existing HDR material appearance changes intentionally; no background, exposure/tone mapping, multi-scattering, or scene-wide HDR. No native toolchain/GPU verification available.

### Next00.92 — HDR Exposure & Tone Mapping

レンダー カメラ・照明に露出EV（−8～+8）、従来クランプ／Reinhard／ACES近似（単純なRGB別の有理曲線）、HDR背景表示を追加。PBRの直接・間接・透過・自己発光の線形和に露出を適用し、トーン曲線からsRGBへ変換する。非PBR・照明なしには変更を加えない。既定値0 EV・従来クランプ・背景OFFで00.91と互換。HDR背景ONかつ画像ありなら独立した全画面GPUパスでRGBEの元レベルをサンプリングし、深度書込なしでジオメトリの背後に描画する。CPU参照も同じ画素中心のカメラレイを使用。正投影でも背景は仮想透視カメラのレイを使う。背景は照明のHDR強度と独立、不透明な素材背景になるため下位素材を覆う。HDRなしでは透明。Flutterレンダープレビューは64×36近似、テクスチャの頂点色変調は従来の近似方式を維持。設定をAVSM renderに保存し既存履歴を利用。既存の影uniformの未使用2成分を内部利用しABIと出力RGBA8を維持。AgX、正式なACES色管理、線形浮動小数点のフレームバッファ、透明面の線形合成、シーン全体のHDR合成・HDR映像出力は未実装。

### Next00.93 — glTF PBR data maps
Self-contained static GLB/glTF now imports/exports normalTexture, metallicRoughnessTexture and occlusionTexture in the existing AVSM material model. Separate AO/MR inputs are packed into linear RGB8 ORM (R=AO, G=roughness, B=metallic), using nearest resampling to the maximum width and height; glTF AO strength is baked into R. Metallic/roughness scalars remain separate. Export packs scalar AO into R and uses a shared glTF texture index for AO/MR, with strength 1. Normal maps re-encode the bitangent sign for the existing V-flip and the AVSM 128-centered convention, retaining strengths 0–2. Existing default normal inheritance is neutralized with strength-zero overrides for unmapped materials. Content-identical export images share one embedded PNG. Same UV0, 1024px image and 2,097,152-pixel AVSM bounds; existing opaque RGB data-image decoder, nearest/clamp sampling, static geometry and flat/reconstructed tangent frame constraints remain. Different image dimensions, RGB8 quantization, discarded authored normals/tangents and color management limit visual equivalence. No emissive image, alpha/transmission, external image files, custom texture transforms, new shader/ABI or Manager changes. OBJ still refuses data maps. Native compilation and devices remain unverified.

### Next00.94 — UV Seam Harmonic Unwrap
Port of StudioUvSeams469: manual seam marks are stored as sorted undirected vertex pairs (`uv_seams`) independent of UV coordinates. Edge mode marks/unmarks, red seam overlay, select marked edges, and clear all. UV island selection, corner selection and packing honor explicit seams; marks do not themselves change UV coordinates. The seam unwrap glues corners only through unmarked, consistently oriented shared edges, constructs connected disk charts, maps their single boundary to an arc-length circle, and solves interior UVs using uniform positive harmonic weights (up to 1024 Gauss–Seidel sweeps, 512 chart nodes / 1024 triangles per chart); rejects closed, multiply connected, nonmanifold-edge, inconsistent-winding, oversized, flipped or nonconvergent charts. Existing coplanar auto unwrap remains the default without marks; explicit seam unwrap can also work on unmarked open disks. Existing UVs are replaced when unwrapping; no texture rebake. Uses existing grid packer and per-corner UVs; no geometry splits, no LSCM/ABF, distortion minimization or texel-density guarantee. Triangle edges can be marked in triangle mode. Base topology changes and enabled topology modifiers are rejected while seam marks exist; coordinate-only operations remain supported. Marking a curve converts the recipe to a mesh (existing undo warning), primitive replacement resets marks. Rust validates metadata and modifier compatibility; it renders baked UVs, does not solve the harmonic map. AVSM old data remains accepted; no ABI/Manager/legacy changes. Native builds and devices unverified.

### Next00.95 — Surface Texture Paint
Adds a dedicated orthographic 3D surface painting dialog to the existing base-color texture controls. Reuses editor projection, per-corner UV and selected material slot. A screen-space circular brush is inverse-mapped into each potentially affected triangle's UV bounding rectangle; texel centers are projected back to screen and clipped by the actual triangle, brush footprint and front-most depth. Separate UV charts are painted independently rather than joined by UV-space stroke interpolation. Brush diameter 2–128 logical pixels, hardness/opacity, stylus pressure (normalized device range; mouse/touch constant), color circle, orbit and zoom. Per-stroke max coverage blends against the original opaque RGB8 image; pointer cancellation discards the stroke, local undo/redo retains eight history entries, Apply uses one existing mesh history transaction. Texture updates on release, not during movement. Existing material texture/UV format and Rust/GLB rendering/export paths reused, no new ABI. Painting requires selected slot faces and valid nondegenerate [0,1] UVs; default UV generated if absent. Enabled geometry modifiers/displacement and target shader graph rejected; overlapping UVs and inherited base textures still share pixels, transparent surfaces count as occluders. No projection-paint dilation, live GPU brush, pressure-specific drivers, separate normal/ORM painting, eraser alpha, texture-layer stack, or perspective projection. Synchronous bounded raster work; performance and device pressure not measured. Native compilation remains unverified.

### Next00.96 — Fixed Topology Sculpt
Ports the five fixed-topology brushes from StudioMeshSculptFix67: Draw, Subtract, Smooth, Flatten and Pinch. A dedicated common orthographic dialog uses front-most triangle picking on the current candidate, local-space radius, smoothstep falloff, area-weighted vertex normals, connected eligible-neighbor flood, optional XYZ reflected brush seeds with maximum overlap weight and symmetry-plane locking. Normalized stylus pressure modulates strength, ordinary touch/mouse uses constant pressure. Stroke resampled at six logical pixels, at most 128 dabs and bounded work; candidate vertices are updated sequentially, but display and history update on release. Invalid coordinates, local face flips or degeneration reject the entire stroke. Existing faces, UVs, seams, materials, weights and logical partition retained via geometry(); curve recipes become regular mesh as in existing geometry edits. Local eight-entry undo/redo, cancel discards candidate, Apply commits existing mesh history. No modifiers/displacement (even disabled), dynamic topology, remeshing, masks, grab brush, full self-intersection checks, live GPU sculpt, exact nonuniform-scale brush outline, or guaranteed symmetry on asymmetric geometry. Uses existing AVSM and Core ABI; no native renderer, Manager or legacy source changes. Native compilation, GPU and physical devices remain unverified.

### Next00.97 — Rest Armature

In 3D mesh editing, open アーマチュア to create and edit a local rest-pose joint hierarchy. Parent-child segments are shown as X-ray bones; select a joint or segment in the preview or the hierarchy. Add roots/children, edit name and model XYZ, drag a selected joint on XYZ, reparent while preserving model-space positions, delete leaves, mirror a branch about the local X/Y/Z origin plane. Dialog undo/redo and the existing outer mesh history are available. `armature` is optional AVSM metadata with stable positive IDs, nullable parents, names and parent-relative coordinates; up to 128 joints and 32 levels, coordinates within ±4. Rust checks the same graph constraints. The renderer does not skin the mesh yet: armature edits do not deform vertices or appear in final video. Mesh edits retain rest metadata; GLB skeletal interchange, pose rotation, inverse bind matrices, weights, FK/IK and animation are not implemented. No Manager/ABI changes.

### Next00.98 — Linear Blend Skinning
アーマチュアに自動ウェイト・バインド（最大4関節、逆二乗距離）、頂点単位の正規化ウェイト編集、XYZ局所ポーズ回転を追加。レスト形状とポーズを分離してAVSM `skin` に保存し、Flutterの評価プレビューとRustの読み込み時評価に接続。バインド中はレスト骨格・形状・モディファイアの変更を制限し、スキン解除でレスト形状に戻る。外部のスキン出力、IK、ウェイトペイント、アニメーションは未対応。


### Next00.99 — Two Bone IK
スキニング・ポーズ画面から「2ボーン IK・ターゲット」を開き、親と祖父を持つ終端関節を選択。モデル座標のXYZ目標、任意のポール、0～180°の曲げ角度範囲（0°が直線）を設定し、計算・プレビューで到達残差を確認して確定する。旧 StudioRigIkFix70 / StudioIkSharedFix70 と同じ解析的2ボーン方式。到達範囲外は最も近い許容距離へ補正し、明示ポールの曖昧な曲げ平面は拒否。既存FK回転2個のみを更新し、レスト形状・ウェイト・関節階層を保持。AVSM保存・Rust描画・Undo/Redoは既存のスキニング経路を再利用する。ターゲット、ポール、角度制限は一回限りの操作設定で、ライブ制約やアニメーションとして保存しない。実コンパイル・実機未検証。

### Next00.100 — Weight Paint
スキニング・ポーズから「ウェイトペイント」を開く。レスト形状の関節別ヒートマップ（青0～赤1）、描画・削除・隣接平均平滑化、目標値、筆圧、画面半径、視点回転、裏面描画切替、X対称と対称関節の明示選択、ストロークUndo/Redoを追加。左右の頂点はローカル座標で相互に一意に一致するものだけ反映し、中央や一致しない点は直接ブラシのみ。ウェイトは最大4関節・合計1に正規化。単独ウェイトを下げる場合は最寄りの別関節へ配分し、別関節がなければ変更しない。平滑化はストローク開始時のウェイトを使用。変更は離した時点で確定し、既存スキン形式・FKポーズ・Rust評価を維持。GPU連続描画、ポーズ形状上のペイント、完全な対称リグ自動対応は未実装。

### Next00.101 — glTF Skin Export
既存の3D素材ドック「GLB出力」「glTF出力」で、バインド済みAVSMのレスト頂点、関節名・親子階層、最大4ウェイト、現在のFKポーズを出力する。UV分割頂点にも元頂点のウェイトを転写し、全プリミティブにJOINTS_0（uint16 VEC4）、WEIGHTS_0（float32 VEC4）を設定。関節IDをskin.jointsの序数へ変換し、レスト関節位置の逆平行移動を列優先float32 MAT4として保存。AVSMオブジェクト変換 Rz Ry Rx とポーズ Ry Rx Rz を別々にクォータニオン化し、オブジェクトの拡縮・回転は関節の共通親へ置く。メッシュノードは単位変換。未バインド骨格、従来非対応の材質・モディファイア等は拒否する。glTF 2.0仕様（https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html）を参照。骨格付き読み込み、アニメーション、モーフ、OBJスキン、頂点法線・接線の完全互換、外部DCC検証は未対応。AVSM、Rust、Manager、ABIは変更なし。


## 00.102 — Workspace Contract Recovery

Re-audit against Foundation05.36 and official reference applications; see `Docs/WORKSPACE-CONFORMANCE-00.102.md`. Eight layout-only presets, M3 filled dock cards, typed timeline folders, independently scoped image/scene views and global playback, nested live pool references, placement-local mesh replacement. The scoped scene view is a composite preview, not a true multi-object 3D scene. Live capture, arbitrary lane loops, AI, 2D rigging, animation and full DAW are not yet migrated. Old layout files remain unchanged; matching workspace names migrate to schema 2. No SDK or real OS/device test in this environment.

## 00.103 — Expressive Folder Reuse

Shared Expressive-inspired theme, responsive workspace selection and folder subtree reuse through Rust Core. See `Docs/WORKSPACE-CONFORMANCE-00.103.md`. Assets remain shared; no frozen library snapshot, lane loop, capture or full Expressive compliance claimed. Foundation and Manager unchanged.

## Next 00.104 SharedLaneLoop
通常レーンのヘッダーでループ ON/OFF。共通 Core の配置時刻評価と PCM 有理数位相を映像・音声プレビューと対応する書き出しに接続。フォルダー境界と有限再生時間を維持する。詳しい仕様・残課題は `Docs/WORKSPACE-CONFORMANCE-00.104.md` を参照。ABI 1 / Manager 3.52 / 5OS 共通ソース維持。実コンパイルと実機未検証。

## Next 00.105 OutlinerBuildRepair
Windows cargo のベベル負数比較構文エラー修正、画像 API 更新、Blender 参考の共通階層ドラッグと選択・表示・ルートドロップ。絶対時刻を維持して親のみ変更。詳細は `Docs/WORKSPACE-CONFORMANCE-00.105.md`。SDK 実コンパイル・5OS 実機未確認。OBS の実配信は未移植。

## 00.106 — Folder Asset Library

Capture a reusable folder subtree in the project, place independent editable copies at the playhead, and import/export its versioned JSON metadata. Media bytes remain references; lane settings, limits and source review in `Docs/WORKSPACE-CONFORMANCE-00.106.md`. No runtime verification claimed.

## 00.107 — Undo Identity Repair

Preserves monotonic IDs across undo/redo, corrects the folder duplication regression assertion, adds branching history tests and registered folder rename/search. See Docs/WORKSPACE-CONFORMANCE-00.107.md. No live capture or full Expressive compliance claimed.

## 00.108 — Media Source Dock

OBS-inspired file media source dock; one atomic asset/lane/placement, actual source duration, ordinary lane repeat/order/mute and existing preview/export. Device capture, streaming encoder and infinite transport are not connected. See Docs/WORKSPACE-CONFORMANCE-00.108.md.

## 00.109 — Continuous Preview

Opt-in whole-timeline repeating preview from both shared docks, monotonic silent clock or continuous cached PCM stream with device-sample phase. Not live capture, encoder, or seamless source-independent broadcast. See Docs/WORKSPACE-CONFORMANCE-00.109.md.

## 00.110 — YouTube Quick Setup

Port the Foundation vector guide and API-free stream-key setup into the shared media dock. Explicit key confirmation and local desktop encoder capability probe; no network streaming or device capture yet. See `Docs/WORKSPACE-CONFORMANCE-00.110.md`.

## 00.111 — Expressive Floating Docks

Common floating card layer, direct move and edge/corner resize, front ordering, drag/menu redocking, workspace schema 3 with schema 1/2 migration. Shared dock card styling with AVS spring approximation and reduced motion. See `Docs/WORKSPACE-CONFORMANCE-00.111.md`. No full Expressive certification, OS window detaching, or legacy feature parity claimed.

## 00.112 — Workspace Profiles

Named custom workspaces, automatic user-layout persistence, workspace-local timeline zoom and lane capture, layout-only workspace packages and restricted external relay cards. Tempo/chord display flags are reserved preferences, not working musical lanes yet. See `Docs/WORKSPACE-CONFORMANCE-00.112.md` for the contract and limitations.

### Next 00.113 WorkspaceTransactions
Custom workspace rename/duplicate/delete, full atomic registry replacement and previous valid profile recovery. See Docs/WORKSPACE-CONFORMANCE-00.113.md.

### Next 00.114 FlutterBuildRepair
Repairs four Dart analyzer errors and ten redundant cast/null operator warnings reported by Windows 00.113. Information-level diagnostics remain visible; warnings and errors still block the build. See Docs/WORKSPACE-CONFORMANCE-00.114.md.

### Next 00.115 FlutterRegressionRepair
Bounded 3D editor dialog and corrected nine reported Flutter regression failures; preserve all tests, current geometry limits and GLB/glTF maps. See Docs/WORKSPACE-CONFORMANCE-00.115.md.

### Next 00.118 ConnectedDockGroups
Connected floating overlap groups with stable strip order and one owner. See Docs/WORKSPACE-CONFORMANCE-00.118.md.

### Next 00.119 AdaptiveDockStrip
Responsive theme strip with 44 logical pixel targets and non-scrolling overflow menu. See Docs/WORKSPACE-CONFORMANCE-00.119.md.

### Next 00.120 MixedDockFocus
Mixed fixed/floating theme strip switching through temporary presentation focus. See Docs/WORKSPACE-CONFORMANCE-00.120.md.

### Next 00.121 DockProfileStability
Serialized profile saves, duplicate suppression, numeric generation ordering and workspace-local timeline display reset.

### Next 00.122 PreviewDockProfiles
Independent persisted preview GPU preference and operation guide display for each workspace and preview dock type.

### Next 00.123 PoolDockProfiles
Per-workspace pool filter, sort and folder visibility.

### Next 00.124 HierarchyPoolFilter
Recursive pool kind filtering with retained ancestors and whole snapshot visibility.

### Next 00.125 HierarchyPoolSort
Pool sorting now applies to siblings and registered folders without changing project order. Outliner retains canonical order.

### Next 00.144: 旧版ドック／フォルダー契約の回帰
共通ドック一覧、フォルダーフォーカス型階層管理、タイムラインと素材プールの双方向D&D、通常レーンへの配置を追加。旧版との対応・未移植項目は `Docs/legacy-dock-folder-contract-00.144.md` を参照。

### Next 00.145: インラインフォルダー展開
旧Avalonia FolderTimelineFix59の開閉操作を復元。通常レーン上のフォルダーをダブルクリック・三角ボタンで展開し、子のレーンを同じ時間軸に表示。展開はドック個別の一時状態。階層フォーカスへの移動は既存メニューから実行。詳細は Docs/inline-folder-timeline-00.145.md。

### Next 00.146: 展開中のレーン移動
階層展開中の縦ドラッグを復元。表示行から同一親内の実レーン差分へ変換し、別フォルダー行・ロック先・選択全体に不適切な移動先では縦移動を行わない。Docs/scoped-lane-drag-00.146.md を参照。

### Next 00.147: フォルダー時間固定
旧Avalonia TimeLocked348 を共通Coreへ移植。固定フォルダーの移動・トリムを拒否し、固定範囲内の子の編集を許可。移動時に未固定の祖先を拡張。Docs/folder-time-lock-00.147.md を参照。

### Next 00.148: フォルダー追加・サイズ変更
未固定の親を素材配置時に自動拡張し、固定範囲外は拒否。フォルダーのみ両端の拡張を許可。Docs/folder-placement-00.148.md 参照。

### Next 00.149: フォルダー範囲外クリッピング
右端縮小で子素材を保持し、映像・音声・書き出しの有効終端を祖先範囲に制限。Docs/folder-clipping-00.149.md 参照。

### Next 00.150: 両端非破壊クリッピング
左端側の範囲交差と負の相対開始位置の保存・再利用を追加。Docs/folder-bidirectional-clipping-00.150.md 参照。

### Next 00.151: 共通タイムライン変形キー
変形キーの追加・編集・削除、線形補間、フォルダー集約、前後移動。Docs/timeline-transform-keys-00.151.md 参照。

### Next 00.152: 変形チャンネルの独立編集
既存タイムライン内の選択素材の変形チャンネル展開・独立キー追加削除・補間。Docs/transform-channels-00.152.md 参照。

### Next 00.153: 共通レイヤー・混在フォルダー契約
通常レーンの所属グループ内展開、フォルダー種別制約解除、祖先順序を優先する合成、直接ドロップ。Docs/universal-layer-contract-00.153.md 参照。

### Next 00.154: 旧Avalonia版の仕様監査・不要UI整理
旧版の正規参照は引き継ぎZIPの Source（Foundation05.39）。仕様・参照箇所・残課題は `Docs/legacy-contract-audit-00.154.md` を参照。未実装のテンポ/コード表示ボタンを削除、フォルダー選択を共通化、廃止済み全体ツリーの分岐を整理。保存データ互換性を維持。

### Next 00.155: 共通ドック基盤整理
ドック登録・表示と配置の境界を整理。旧番号付きドックは互換一覧へ移動、登録済み標準ドックと外部ドックは全ワークスペース共通。既存タブ・浮動ドックの再表示、素材直下のキー展開とレーン移動の座標を接続。詳細は `Docs/common-foundation-00.155.md`。

### Next 00.156: 共通ドックサービス基盤
編集用Coreの所有をProjectSessionへ統合し、DockServices、共通転送参照、実処理に接続したProductionJobsを追加。旧Foundation05.39の55登録枠を移植台帳として保存（未移植ドックを空登録しない）。詳細は `Docs/shared-dock-services-00.156.md` と `Docs/legacy-dock-inventory-00.156.json`。

### Next 00.157: 共通プロジェクト再生基盤
ProjectTransport が共通再生・時刻・PCM寿命管理を担当。DockServicesを全ドック共通の単一スコープに移動。個別ドックの追加なし。詳細: `Docs/shared-project-transport-00.157.md`。

### Next 00.158: 共通基盤集中改修 1/3
ProjectEdits・ProjectTransfer・DockHost に既存操作を集約。素材選択は ProjectSession が所有する。個別ドックの追加なし。詳細: `Docs/common-foundation-00.158.md`。

### Next 00.159: 共通基盤集中改修 2/3
旧版の均一フォルダー変形、ProjectFocus、配置ID、OSエンコーダー候補の接合契約を共通化。詳細: `Docs/common-foundation-00.159.md`。

### Next 00.160: 共通基盤集中改修 3/3
独立ドックの登録factory、不変プロジェクトスナップショット、旧版レーン順とミキサー属性の読み取り互換性を整理。第二段階の移植契約と未検証事項: `Docs/common-foundation-00.160.md`。旧版との出典照合: `Tests/legacy_port_contract.py <handoff ZIP>`。

### Next 00.161: Phase 2 / 素材プール再移植
旧版pane 5/6を独立ドックとして再実装。意味ラベル・サムネイルカード・汎用登録・フォルダー閲覧を共通プロジェクトに接続。残る同等性差異は `Docs/material-pool-port-00.161.md`。

### Next 00.162: Phase 2 / タイムライン再移植（第1パス）
固定時間ルーラー、レイヤー直上・直下追加、ミュート・ソロ・ロック、確認付き削除を共通Coreへ接続。旧版との差異は `Docs/timeline-port-00.162.md`。

## Next 00.171 — PianoRollMidiPort
See `Docs/piano-roll-midi-port-00.171.md`. Independent piano roll and instrument browser, real SMF file edits (copy-on-write) and legacy additive PCM through the common mixer. UST export only; OpenUtau, SoundFont and real-time note audition are not connected. No native build/runtime verification in this environment.

## Next 00.172 — SpeechProductionPort
See `Docs/speech-production-port-00.172.md`. Independent AI center and speech/dialogue dock, local VOICEVOX-compatible HTTP with provider identity, max six speakers, Opus and atomic placement. Existing running engine only; no auto-install, article LLM or native speech runtime yet.

## Next 00.173 — ArticleAiEditPort
See `Docs/article-ai-edit-port-00.173.md`. Integrated article source and staged LLM dialogue, explicit confirmation, independent bounded transform AI edit, source image URL candidates only. External running loopback OpenAI-compatible server required; no native runtime or auto-install yet.

### Next 00.174 — ReferenceMediaPort
Phase 2 pass 14: reference image search/preview/provenance registration; static page links and article handoff; staged local vision descriptions and downstream text context. See `Docs/reference-media-port-00.174.md` for limits; full browser automation and video analysis are not implemented.

- 00.175: Phase 2 image generation and media analysis dock port; see Docs/generation-analysis-port-00.175.md.

### 00.176 internal AI policy correction
External AI runtime connections are disabled; bundled Python workflow validation source and isolated CPython C bridge are introduced (host proof only). Android adjacent YouTube Studio launch is restored at source/staging level; internal AI target packaging and inference remain pending. See `Docs/internal-ai-policy-00.176.md`.

### 00.177 shared media source port
Independent 映像・音声入力 dock and shared file source chooser in live dock; existing pool assets can be reused as loop placements without duplicating asset identity. Native capture/recording/streaming remain unconnected. See `Docs/live-input-port-00.177.md`.


### Next00.178 — DesktopCompileRepair
Fixes the four source causes of the eight Windows analyzer errors in the user log. No further dock migration or equivalence certification. See Docs/desktop-compile-repair-00.178.md.

### Next00.180 — SymmetricDockLayout
Common fixed header drag-to-float and four-direction local edge resizing with near-boundary snapping; normal and free split layouts share the active DockTreeView. See `Docs/Next00.180.md`. No additional dock equivalence certification.

## Next00.181 — DockAppearanceProjectMidi
00.180からのexact-base更新。固定/重複ドックのクリックとドラッグ分離、固定高さの色帯とテーマ色ホバー表示、共通外観設定、プロジェクト保存先選択/名称編集、MIDI常時表示/音源ドロップ/素材ID維持を追加。旧Avalonia版のfork371保存契約を参照。OpenUtau実歌唱は未接続。詳細は Docs/Next00.181.md。実コンパイル・実機は未検証。


## Next00.182 — FixedDockPlacementDefaults

固定タブのみ色帯を分割。クリック可能なホバー名、旧版準拠のタイトル/左右/下端ドロップ、浮動タイトルの通常ドラッグによる再固定、4ワークスペースの比率付き既定配置、個別初期化を追加。詳細は Docs/Next00.182.md。

## Next00.183 — ModelingWorkspaceShortcuts
共通ショートカット・クリップボード、既存3D編集の常設化、通常フォルダーへの形状一括作成、3Dプロパティ、素材ID維持。旧版全機能との同等性は未完了。詳細は Docs/Next00.183.md。

## 00.184 — ModelingModalInteraction
- 3D集中改修継続。G/R/Sのマウス追従と軸制約・数値入力・確定取消、B範囲選択、O比例編集、増分スナップ、2種ピボット、Zシェーディング切替を共通MeshEditorへ接続。旧版の全シーン編集は未完成、DAWへ移行しない。詳細と検証範囲は `Docs/Next00.184.md`。配布は00.183からのexact-base Next ZIP。

## 00.185 — ScenePoseGpuView
- 3D集中改修継続。共通配置IDにXYZ姿勢を保持、一括確定と共通中心グループ変形、既存GPU深度パスを再利用した複数メッシュのソリッドシーン確認。シーン全体PBR・カメラ/ライト・通常合成と出力への接続等は未完成。詳細 `Docs/Next00.185.md`。00.184からのexact-base ZIP。

## 00.186 — SceneHierarchyMaterial
- 旧StudioModelingPose451 / StudioModelingScene448 のワールド姿勢・親子伝播を共通配置IDへ移植。同一タイムラインフォルダー内のネイティブメッシュに対応、循環とシアーを拒否、複製・コピー・フォルダー素材配置で親IDを再マップする。XYZグループ回転、軸拡縮、中央値/境界/個別/入力カーソルピボット、最後に選択したオブジェクトのローカル軸を共通Coreで処理。既存GPUシーン確認に材質モードを追加し、個別材質・UV・法線/ORM・ノードと全体透明順序を使用。共有プレビュー照明のみ。旧版との完全同等ではない。詳細 `Docs/Next00.186.md`。00.185からのexact-base ZIP。

## 00.187 — SceneCameraGpuOutput
- Foundation05.39 camera projection contract connected to common folder metadata and GPU camera clipping; one saved camera + directional light, revision/lock validation, undo/redo, camera preview, F12 and PNG still-frame save. Not legacy multi-light ray tracing or timeline movie output. See `Docs/Next00.187.md`; no DAW migration. Exact-base 00.186→00.187.

### Next00.188 — SceneDirectEditGlb
See Docs/Next00.188.md for legacy references, implementation and limits.

### Next00.189 — SceneAnimationComposite
See Docs/Next00.189.md for shared camera composition, placement pose keys and remaining parity gaps.

## 00.190 SceneParityBatch
- 共通Core: 複数AVSM配置の形状変更を一括コミット、コレクション多重所属と階層非表示、カーソル/選択吸着、姿勢キー補間、親アニメーション追従（明示選択）。
- Flutter: F9直前G/R/S調整（軸付き移動・回転・拡縮）、複数メッシュ全頂点移動、カメラ/照明プリセット、前面三角形の頂点/辺/面へカーソル吸着。
- GPU: 既存の共通影パス（固定24単位範囲）と、表示中の先頭HDR付きAVSMの環境アトラスをカメラ合成へ接続。間接光はIBL近似、HDR回転はカメラ相対。
- GLB: AVSの静止シーン復元メタデータ付き出力を既存フォルダーへ一括復元（00.190以降のAVS出力限定、最大32配置、128MiB。アニメーションは含まない）。標準GLBの描画データと別にAVSMデータを保持するため容量が増える。
- 未完: 個別要素の複数メッシュ同時編集、独立カメラ/ライトオブジェクト・多灯同時照明、完全なコレクション管理/ビューレイヤー、広域影/光線追跡、ドラッグ中の幾何吸着、全トポロジー操作F9、汎用GLB再構成、真の親子相対キー/グラフエディター。完全同等性未達。実機コンパイル/GPU検証未実施。

## Next00.191 – SceneEditInterchange
Static standard GLB scene import, per-placement batch element edit, F9 topology replay. See Docs/SceneEditInterchange191.md.

## Next00.192 — MultiLightScenePicking
- Camera material pass: 1 legacy white directional + 7 separately configurable RGB directional lights, each with its own depth layer. Shared ambient and fixed 24-unit shadow volume; no point/area lights, ray tracing or independent scene light placement yet. Old projects default to zero-strength additional lights.
- Standard GLB directional-light import/export (max 8 incl. one white primary; max 7 colored). Camera view and material view object/cursor ray picking. Surface picks use evaluated geometry, not alpha-tested texel visibility.
- Collection membership add/remove/replace atomically; per-path controls retain other memberships. Last membership cannot be removed.
- No claims of full parity or SDK/GPU execution. Remaining: multi-mesh direct element editing, independent cameras/lights, path-traced lighting, live snap, full F9, animated/skinned scene GLB, parent-relative curves, collection view layers.
- F9 also adjusts bevel segments and loop-cut count (1–8). Pose key curve display with source tick, full TRS and outgoing easing edits via common history. No free Bezier handle editor or new parent-relative format.

## Next00.193 — SceneElementLayersCurves
See `Docs/Next00.193.md`. Direct scene base element picking with atomic batch commit, collection membership D&D and independent view/render layer masks, parent-local pose keys, bounded Bezier timing handles and AVS GLB key metadata restore. Partial parity only; native SDK and device checks remain unexecuted.

## Next00.194 — LegacySceneClosure
See `Docs/Next00.194.md`: legacy world-space multi-mesh edit, collection registry and object visibility, point/area light direct shading and GLB conversion, named camera import/export, orthographic cursor placement, F9 slide/bisect/boundary replay and evaluated parent key registration. Incomplete parity; no SDK or device verification. Next development focus: DAW, retaining outstanding 3D limitations.

## Next00.195
DAW SoundFont選択導入・音色設定・ドラム割り当て、マイク録音、テンポ／コード行、プラグイン登録を追加。詳細と未接続事項は `Docs/Next00.195.md`。

## 00.196 — DAW tone and sound bank setup
See `Docs/Next00.196.md` for exact scope, migration and verification.

### Next00.197 — CompileRegressionGuard
Fix logged State.activate collision and two other analyzer warnings; targeted lifecycle guard. See Docs/Next00.197.md.

## Next00.198 — DAW bus routing and chord progression
See `Docs/Next00.198.md`. Shared PCM bus/send/return graph and legacy chord generation; SDK/device verification pending.

## 00.199

旧版DAWワーカーのデスクトップ向けオフライン実行を接続。詳細は `Docs/Next00.199.md`。DAW集中移植後は全5OS共通の内蔵合成音声・AI・ComfyUI互換Python・cppランタイムのワンタップ導入を優先する。


## 00.200 — DAW MAIN試聴インサート
旧版の持続PCMワーカーを使うデスクトップ向け試聴用エフェクトを追加。音源エクスプローラーのプラグインから明示的に接続し、ミキサーでパラメーター変更・解除。保存と書き出しには未接続、レイテンシ0の報告が必要。実機未検証。詳細は `Docs/Next00.200.md`。

## 00.201 — DAW FX state and automation
- Legacy native state/parameter IPC, explicit MAIN audition preset capture/restore, stopped native editor, one-parameter sample-clock automation (step, linear, smooth). See `Docs/Next00.201.md` for constraints and verification. Existing 48 kHz output, compile guard and exact-base update preserved. No auto-load or project/export FX yet.

## 00.202 — DAW live instrument preview
Legacy native 399 instrument session, keyboard / selected MIDI audition, exclusive transport device lease. See `Docs/Next00.202.md` for limitations and tests. DAW migration remains the priority before all-OS voice/AI/Python/cpp setup.

### Next00.203 — DawPlacementRender

See [Docs/Next00.203.md](Docs/Next00.203.md). Reversible selection-local plugin render assignment to the existing MIDI placement; same Rust mixer for preview/export. Not a live timeline instrument.

### Next00.204 — DawLaneBuiltinInsert
Common lane FX: legacy 5-band EQ, linked compressor and four-tap reverb before the lane fader/send. Project journal, bypass, preview/export, no external dependencies. See [Docs/Next00.204.md](Docs/Next00.204.md) for scope and unverified items.

### Next00.205 — DawPitchFormant
Legacy monophonic F0 analysis and unchanged Rubber Band R3 pitch/formant worker, selected audio placement replacement via common Core/Opus and Undo. Desktop private Python and explicitly approved R3 library required. See [Docs/Next00.205.md](Docs/Next00.205.md) for verification and remaining limits.

- **00.206**: legacy placement-local chord following in common PCM playback/export; see `Docs/Next00.206.md`.

## Next00.207 — external MIDI capture
See [DAW external MIDI capture](Docs/Next00.207.md).

- 00.208: Native MIDI device adapters for Android/iOS/macOS; shared recording dialog; see Docs/Next00.208.md. SDK/device verification pending.

### Next00.209 DawWaveStretch
Shared native WSOLA waveform time editing, based on Foundation PreviewStretch377. See Docs/Next00.209.md for limits and verification.

### Next00.210 — DAW input monitoring
Optional external MIDI recording monitor, translated from the legacy fixed voice engine. Uses the shared Flutter audio bridge and leaves normal MIDI synthesis unchanged. See `Docs/Next00.210.md` for scope and verification limits.

### Next00.211 — DAW tone modes
Optional source-domain two-tap delay, chorus, and built-in mono/glide; see `Docs/Next00.211.md` for reference provenance and limits.

### 00.212 — DawLaneLiveInsert

Legacy StudioDawRouting375 lane insert preview: opt-in, one lane, zero reported latency, non-repeat, live parameters before fader and bus/send; see `Docs/Next00.212.md`. Export and project binding remain unconnected.

## Next00.213
Multiple lane preview chains and per-insert presets/automation; see Docs/Next00.213.md.

## Next00.214
Explicit project FX chain snapshot, authorized restoration and offline Float32 WAV using the existing staged PCM path; see `Docs/Next00.214.md`. Opus/video external FX and PDC remain incomplete.

## Next00.215
Authorized external FX chain to WAV/Opus/AVI through a single post-FX PCM stage, exact sample validation and AVI final-frame padding; see `Docs/Next00.215.md`. PDC/live instruments remain incomplete.

## Next00.216
Fixed reported plugin latency compensation for WAV/Opus/AVI exports, translated from Foundation StudioNativeExport388. Sequential lane-stage alignment before the existing mixer, then MAIN alignment. Zero-latency streaming unchanged; real-time nonzero latency and unknown latency remain rejected. See `Docs/Next00.216.md`.

## Next00.217
MAIN-only fixed-delay live streaming lookahead, reusing the legacy native worker and existing PCM buffer/clock. Non-repeat preview supports reported delays up to 48000 frames, with exact final drain. Lane-specific PDC is still export-only. See `Docs/Next00.217.md`.

## Next00.218
Fixed-delay lane preview PDC with independent bounded pre-fader capture, per-stage streaming alignment and the existing mixer/MAIN path. See `Docs/Next00.218.md` for memory cost and verification limits.

## Next00.219
Authorized single-placement live instrument into ordinary staged PCM mixer; see `Docs/Next00.219.md` for restrictions and verification.

## Next00.220
Multiple approved live instrument placements (up to eight), mixed ordinary lanes with dry PCM preserved, per-placement removal and independent workers. See `Docs/Next00.220.md` for limits and tests.

## Next00.221 — DawLiveInstrumentExport

承認済みの複数ライブ楽器をWAV・Opus・AVI出力に接続。遅延付きFXは楽器音を一度だけ生成し、補正済みPCMを共通ミキサーへ渡します。詳細・制限・検証は `Docs/Next00.221.md`。

## Next00.222 — DawSavedInstruments

ライブ楽器の接続情報をプロジェクトへ記録し、信頼承認後に一括復元。未復元・不一致のままの通常再生と音声付き出力を拒否します。詳細は `Docs/Next00.222.md`。

## Next00.223 — DawInstrumentState

ライブ楽器の初期音色・専用GUI編集後の内部状態を配置単位で記録・承認復元し、再生・書き出しの新規ワーカーへ適用します。詳細は `Docs/Next00.223.md`。

## Next00.224 — DawBusInsertGraph

グループBUS・FX RETURNの独立合算バッファと内蔵EQ／コンプレッサー／リバーブを共通ミキサーに接続。内蔵バスFX未使用時は従来経路を維持。詳細は `Docs/Next00.224.md`。

## Next00.225 — DawMicrophoneMonitor

マイク録音に任意の入力モニターを追加。OFF時は従来WAV録音を維持。ON時はPCM16モノラルを保存しながら減衰ステレオモニターへ分岐。詳細・制限は `Docs/Next00.225.md`。

## Next00.226 — DawMicrophoneOverdub

伴奏再生中の独立マイク録音、再生クロックに基づく配置位置、±500ms手動補正、再生終了位置を維持する一括登録。詳細・制限は `Docs/Next00.226.md`。

## Next00.227 — DawMidiOverdub

伴奏付き外部MIDI録音、入力準備時刻と再生クロックからの配置推定、±500ms手動補正、停止位置と録音配置の独立した一括登録。00.226のマイク録音コマンドのRustフィールド束縛漏れを修正。詳細・制限は `Docs/Next00.227.md`。

## Next00.228 — DawBusStageAbi

BUS／RETURNの合算後・フェーダー前の段階的PCM取出し・戻しAPIを追加。共通Dartから既存プラグインワーカーへ渡す低レベル関数も追加。GUI・通常再生・書き出しへの外部BUS FX接続は未完成。詳細は `Docs/Next00.228.md`。

## Next00.229 — DawBusLiveExport

登録済み外部FXをBUS／RETURNへ承認接続し、通常再生・WAV／Opus／AVIへ反映する経路を追加。セッション内のみ、遅延0・非リピート。ミキサーの公開パラメーター・解除対応。詳細は `Docs/Next00.229.md`。

- Next00.230: BUS/RETURN外部FXの保存・承認復元、共通プリセット・専用GUI・曲線、復元時の変数束縛修正。詳細 `Docs/Next00.230.md`。

- Next00.231: 外部FX音声出力最大5分・AVI既存フレーム上限、加工済みWAVブロック読み込み、遅延0 BUS FXとレーン／MAIN PDC併用。詳細 `Docs/Next00.231.md`。

- Next00.232: Foundation楽器固定遅延補正の移植、ライブ楽器と遅延レーンFXの併用、共通の非リピート再生・書き出し。詳細 `Docs/Next00.232.md`。

- Next00.233: BUS/RETURN固定遅延補正（段別PCM準備と試聴・WAV/Opus/AVI共通化）、共通ドック右端非表示ボタン、DAW OS依存パス・機器能力の5OSアダプター移管。詳細 `Docs/Next00.233.md`。
- Next00.234: ワークスペース外側スクロール廃止とビューポート内タブ適応、横長ドック共通ヘッダー、ワークスペース追加右寄せ、下部エラー表示、固定遅延付き鍵盤試奏と譜面PDC。詳細 `Docs/Next00.234.md`。

- Next00.235: 共通素材転送、ドラッグ優先の重複解消、階層フォルダーの左端基準伸縮、横長ドック・Materialスライダー、ライブ楽器途中再生の事前処理。詳細 `Docs/Next00.235.md`。


## Next00.236 — MediaCompatibility
See Docs/Next00.236.md. New desktop media import and repair normalize unsupported formats into the shared playback format; mobile generic decoding is not yet implemented.

## 00.237 — LongMediaNativeAudio

See `Docs/Next00.237.md` for original-resolution CFR import, OpenDML/RF64 streaming, native audio adapter migration and remaining mobile-video limitations.

## 00.238 — MediaExportMobileVideo

See `Docs/Next00.238.md` for common full-range export, OpenDML AVI and Android/iOS native compatibility import; actual native builds and device tests pending.

## 00.239 — MediaMp4Export

See `Docs/Next00.239.md` for shared MP4 H.264/HEVC + AAC export and native Android/Apple encoder migration. PNG staging, real platform builds and device verification remain limitations.

## 00.240 — MediaStreamingPipeOpus

See `Docs/Next00.240.md`: direct RGBA stdin MP4 on desktop, disk-paged long Opus playback, WAV/RF64 compact import, and reduced playing-frame scheduling interval. Mobile PNG staging, direct original video and VFR remain open.

## 00.241 — MediaNativeQueueSequential

See `Docs/Next00.241.md`: native Android/Apple MP4 via bounded RGBA handoff, sequential Android MediaCodec and iOS AVAssetReader normalization with actual PTS selection. Original direct playback, true VFR, zero-copy, and device proof remain open.

## 00.242 — MediaVfrIndexed

00.241からのexact-base差分。AVS内部のAVV形式で元動画のフレームPTSを保持し、既存GPU合成とPCMページ読み込みへ接続。デスクトップFFmpeg・Android MediaCodec・iOS AVAssetReaderの既存連続デコーダーを再利用。非対応時は旧CFR AVI経路へ代替。元動画の直接デコード／ゼロコピーではない。詳細・検証限界は `Docs/Next00.242.md`。

## 00.243 — MediaOpusDemandLongFx

00.242からのexact-base差分。Avalonia版の順次Opus読取と64bit/RF64書き出し方式を共通Coreへ移植。Opus再生は全PCM一時保存不要（後方キャッシュミス時は先頭から再デコード）、外部FX付き書き出しの独立5分制限を撤廃。実コンパイル・実機試験は未実施。`Docs/Next00.243.md` を参照。

## 00.244 — MediaDirectDesktop

00.243からのexact-base差分。旧版の連続FFmpeg方式を元動画RGBA取得に移植。デスクトップの一般動画はPTS索引＋PCMを保存し、JPEG全フレームの事前変換を省く。モバイルは既存AVV/AVI取り込みを維持。詳細は `Docs/Next00.244.md`。

### Next 00.245
Apple native direct video index and decode (iOS/macOS), native macOS compatibility fallback, repeated-frame and LRU session reuse. See Docs/Next00.245.md.

### Next 00.246
Android native direct indexed video, JNI direct RGBA buffer, both Android ABIs, shared AVD/PCM/GPU path and existing AVV/AVI fallback. See Docs/Next00.246.md.

### Next 00.247
PTS-verified input seeking for all five OS adapters, bounded recent frame cache, native seek ABI and conservative sequential retry. See Docs/Next00.247.md.

### Next 00.248
Foundation-derived desktop GPU decoder preference with PTS-checked CPU fallback, Linux VAAPI upload in MP4 raw pipe, bounded 8 MiB Opus requested-page LRU. See Docs/Next00.248.md.

### Next 00.249
Foundation-derived stereo PCM contract extended to explicit 3–8 channel WAV/RF64 layouts, valid-bit alignment, Android positional PCM RF64 handoff, source-format metadata and Opus source-stamp validation. See Docs/Next00.249.md. Native builds not verified.

### Next 00.250
Final focused media migration: desktop tagged HDR PQ/HLG to SDR direct decoding, paged PCM source identity at page/block boundaries, and streaming analysis WAV generation. See Docs/Next00.250.md for remaining limitations and test status. Native builds/device tests not verified.

### Next 00.251
Shared environment setup entry across workspaces; verified DAW private worker, GeneralUser GS reuse, desktop FFmpeg/FFprobe setup and missing-dependency retry. Native mobile media and explicitly unavailable AI/speech engines remain distinct. See Docs/Next00.251.md. SDK/device validation pending.

### Next 00.252
Settings-only common environment catalogue; approved desktop CPython bootstrap and DAW dependency resume; Foundation-pinned llama.cpp runtime provisioning with hash-verified resumable acquisition, bounded archive staging and runtime receipt validation. Model/inference and mobile runtime deployment remain unconnected. See Docs/Next00.252.md. SDK/device validation pending.

### Next 00.253
Settings-only VOICEVOX CORE and whisper.cpp provisioning, Foundation asset identities and copied synthesis worker, staged publication after execution checks, verified offline reuse. Desktop only; production speech/transcription, mobile engines, and real SDK/device verification pending. See Docs/Next00.253.md.

### Next 00.254
Settings-only OpenUtau host / Teto UTAU bank provisioning and installed VOICEVOX production bridge. Reuses Foundation headless host, manager and voicebank staging. Desktop source connection; real upstream downloads, SDK/device builds and singer synthesis pending. See Docs/Next00.254.md.

### Next 00.255
Settings-only desktop AivisSpeech fixed-release installer, split archive verification and owned engine smoke test; approved build dependency discovery and provisioning for OpenUtau and whisper.cpp. Official distribution, SDK and application builds remain untested. See Docs/Next00.255.md.

### Next 00.256
Desktop AivisSpeech owned per-job production session, voice catalogue and dialogue/Opus wiring. Byte-identical Foundation Teto speech-like worker reused by settings-only prerequisite setup and short PCM probe. Real official models and application builds remain untested; Teto normal speech and mobile environments remain incomplete. See Docs/Next00.256.md.

## 00.257 — TetoWhisperModelExecution
- 設定画面の環境導入を維持。話し声風重音テトの通常読み上げ、固定Whisper tiny/base取得・CPUモデル起動検査・文字起こし候補への接続。デスクトップのみ。実機・実SDK未検証。詳細: `Docs/Next00.257.md`。

## 00.258 — LlamaModelExecution
- 設定画面へ内蔵LLM推奨GGUF取得・CPU実行検査を統合。旧Avalonia候補・固定コミット/SHA-256・管理下llama-serverを再利用し、記事台本と変形提案へ接続。外部接続なし。デスクトップ限定、実モデル・実SDK未検証。詳細: `Docs/Next00.258.md`。

## 00.259 — EmbeddedPythonResolver
- 設定画面の内蔵Python導入をLinux x64/ARM64（CPython 3.10–3.13共有SDK）へ接続。専用CPythonホスト・標準ライブラリ・固定旧版resolver/graphとpackaging 25.0を隔離し、7ノード検証・依存関係表示へ接続。SDK導入は対応OSパッケージ管理で承認付き。Linux x64実ホスト検証済み、Flutter・Rust・他OS実行未検証。wheel取得・インストール、画像推論、全OS内蔵環境は未完成。詳細: `Docs/Next00.259.md`。

## 00.260 — PrivateWheelAcquisition
- 設定画面の純Python依存wheel準備をLinux専用CPythonに接続。旧版resolver・wheel検査を再利用してPyPIメタデータから固定版の依存閉包を選定し、承認後にSHA-256検査付き取得・オフライン再検査を行う。任意コード実行・ネイティブwheel・画像推論は未接続。詳細: `Docs/Next00.260.md`。

## 00.261 — PrivateWheelExecution
- Linux専用CPythonに、旧版の標準互換ノード（EmptyImage/ImageInvert/SaveImage）と検証済み純Python wheelによる限定カスタムノード実行を接続。設定画面で個別モジュールのインポート検査、ハッシュ付き承認、実行前再検査。拡散推論・ネイティブwheel・他OSの内蔵CPythonは未接続。第三者コードはサンドボックスではない。詳細: `Docs/Next00.261.md`。

## 00.262 — DesktopPrivatePython
- 旧Avalonia版の依存resolver・グラフ実行コードとLinux専用CPythonを再利用し、Windows x64の専用CPythonコピー／隔離、macOS x64・ARM64の専用Cホスト／dylib接続を設定画面に追加。依存wheel取得・インポート・限定互換ノード実行は共通経路。Linux実行回帰・Windows配置と共通起動スクリプト試験・macOSリンク指示模擬検査済み。Windows/macOS実機は未確認。モバイル・ネイティブwheel・拡散推論は未完成。既存内蔵Pythonは設定から再構築（wheelキャッシュ保持）。詳細: `Docs/Next00.262.md`。

## 00.263 — AndroidBundledPython
- Avalonia版Android固定CPython 3.14.10 ARM64アーカイブ配置処理と共有グラフを再利用。APKビルド時の取得・SHA-256検査・NDKリンク・APK格納、設定画面での展開・全ファイル照合・破損修復、グラフ依存関係検査と標準3ノード実行のソース接続を追加。Android API 26+ ARM64のみ、実Androidリンク・端末未確認。JVM展開試験とLinux上の実CPython C ABIによる標準ノードPNG照合は合格。iOS、ネイティブwheel、拡散推論は未完成。詳細: `Docs/Next00.263.md`。

## 00.264 — iOSBundledPython
- Avalonia版iOS固定CPython 3.15.2のXCFramework取得・ARM64実機選択・拡張Framework配置を再利用。iOS 16+向け署名前アプリに同梱する経路と共通設定での資産照合・標準互換ノード実行を追加。実Linux CPythonで新規永続Cブリッジを連続実行、試験用Mach-O配置・改変拒否を確認。iOS SDKリンク・署名・実機未確認。Windows上のNext Apple cross-buildは未対応。詳細: `Docs/Next00.264.md`。

## 00.265 — DiffusionEnvironment
- Avalonia版固定stable-diffusion.cpp C++ブリッジを再利用し、Linux/macOS CPUランタイム構築・zlib検査、SD 1.5 safetensors取得・推論検査、画像生成ドックと共通素材登録へのソース接続を追加。実C++リンク試験は試験用sd API。公式本体/実モデル/全体ビルド/実機未確認。詳細: `Docs/Next00.265.md`。

## 00.266 — LlamaAcceleratorSelection
- Avalonia版固定Windows x64 CUDA 12.4 / Vulkan配布物、GPU列挙・RAM/VRAM概算による選択、NPU候補検出を再利用。設定で承認済み導入後のみ自動選択、CPUへの事前フォールバック、LLM実行と導入の排他を追加。試験用ランタイムで検証。実Windows/GPU・全体ビルド未確認。詳細: `Docs/Next00.266.md`。

## 00.267 — NativeNumpyEnvironment
- 旧Avalonia版NumPy固定版2.2.6・数値/IMAGEテンソル検査を再利用し、デスクトップ専用CPythonのABIに合う公式PyPI wheel選定・承認・SHA-256照合・安全な一時展開・実演算後登録を追加。設定から導入、標準3ノードのCPU float32 IMAGE経路へ接続。Linux CPython 3.13.5上でローカルNumPy 2.3.5を再梱包した実行試験に合格。公式2.2.6取得・他OS実行・全体ビルド未確認。詳細: `Docs/Next00.267.md`。

## 00.268 — NumpyCustomTensorExecution
- Avalonia版の `execute_custom` と `ImageTensorE11c4b` を変更せず再利用。NumPyの固定版・SHA-256に紐づく別の純Python wheelキャッシュ、NumPy依存条件を満たす版の探索・取得・検証、承認付きインポート・限定IMAGEカスタムノード実行を追加。Linuxの実CPython/NumPy 2.3.5（試験用再梱包）で実行検証済み。製品版2.2.6固定。公式取得・全体ビルド・他OS実機未確認。詳細: `Docs/Next00.268.md`。

## 00.269 — NativeTorchCpuEnvironment
- Avalonia版の `torch_tensor_probe`、`validate`、`ImageTensorE11c4b` を変更せず再利用。Linux x64 CPython 3.11〜3.13向けの新規固定CPU PyTorch 2.10.0+cpuと9依存wheelの導入計画・承認・ハッシュ照合・安全な展開・実演算後登録、標準3ノード実行を追加。Linux CPython 3.13.5、実PyTorchと実依存パッケージの再梱包で検証。公式取得・他ABI・GPU・拡散推論・全体ビルドは未確認/未対応。詳細: `Docs/Next00.269.md`。

## 00.270 — TorchCustomTensorResume

- 旧版 `execute_custom`・`ImageTensorE11c4b`・依存関係resolverを変更せず利用し、Linux x64 CPU PyTorch用の純Python依存wheel探索・固定ランタイム照合・別キャッシュ・実インポート・限定IMAGEカスタムノードを接続。大容量wheel取得のハッシュ別途中ファイル・Range再開・SHA-256検証を追加。実CPython 3.13.5と実PyTorch 2.10.0+cpu（ローカル再梱包）、模擬HTTPで試験。公式取得、他OS、GPU、拡散推論、全体コンパイルは未確認/未対応。詳細: `Docs/Next00.270.md`。

## 00.271 — DiffusionGraphExecution

- Avalonia R103の基本7ノードコンパイラーを既存stable-diffusion.cpp CPUブリッジへ接続。指定CFG・Euler/Euler ancestral・discrete/karrasを新グラフABIで反映し、チェックポイント名を厳密に照合。旧ランタイムとモデルキャッシュを保持し、新ABIの導入検査後に生成へ復帰。Linux/macOSソース対応、C++試験用APIで検証。実モデル・公式ソースの完全ビルド・Flutter/Rust・実機は未確認。詳細: `Docs/Next00.271.md`。

## 00.272 — AndroidBundledWhisper

- Foundation05.39 Android E10d C++ Whisper bridge directly reused with its fixed commit; NDK/CMake ARM64 CPU APK staging and artifact checks. Common Settings tiny/base model acquisition, hash/Range checks and inference probe; existing media analysis, SRT and material metadata connection. 300-second mobile limit, cooperative cancellation and model release. Linux fixture API C++ test 7/7, desktop Whisper regression and staging/lifecycle checks pass. Real NDK/model/Dart/Flutter/Rust/device execution unverified. Details: `Docs/Next00.272.md`.

## 00.273 — iOSBundledWhisper

- Reuse Avalonia Apple340 C bridge (CPU selected) and move bounded mobile Whisper file-job ABI to common Core. Fixed source iPhoneOS ARM64 framework build/attachment, existing tiny/base acquisition and timestamped analysis/SRT connection. Opt-in Settings cancellation for mobile Whisper download/probe; keep partial download and previous selection until verified. Native fixture tests iOS 7/7 and Android 7/7, desktop regression, 5OS staging 6/6, lifecycle 3/3. Actual SDK build/signing/model/Dart/device tests unverified; Metal disabled. Details: `Docs/Next00.273.md`.

## 00.274 — MobileBundledLlama

- Reuse Foundation Android E10 CPU llama.cpp bridge and b6500 commit for Android/iOS ARM64. Common native file-job ABI, verified model acquisition and resumable download, bounded short article/transform generation, cancellation and resource release. Native fixture 9/9; desktop LLM, mobile Whisper, staging/lifecycle regressions pass. Actual SDK/model/Dart execution unverified; see `Docs/Next00.274.md`.

## 00.275 — AndroidBundledVoice

- Reuse the exact Foundation E10d Android VOICEVOX staging script, fixed CORE 0.16.4 / ORT 1.23.2 / dictionary 1.11 and R141ifix14a 0.vvm SHA. APK-only native libraries, shared settings data acquisition and resumable download, dictionary repair, native metadata / adjusted synthesis / existing speech production routing. Host fixture C and Kotlin/JVM tests 8/8; actual Android SDK, official assets and Dart execution unverified. See `Docs/Next00.275.md`.

## 00.276 — iOSBundledVoice

- Reuse Foundation AppleVoice342 XCFramework acquisition, device slice selection, dictionary and notice staging. Use the same native voice275 ABI on Android and iOS, with linked ORT init on iOS and iOS available-process-memory guard. Shared settings VVM acquisition, metadata, adjusted speech, conversation and existing Opus/material routing unchanged. iOS app-bundled dictionary is verified rather than rewritten. Host fixture tests 10/10; Android voice regression 8/8. Official runtime download, SDK linking/signing and device execution not verified. See `Docs/Next00.276.md`.

## 00.277 — MobileAivisFrontendBert

- Move the unchanged Foundation Japanese frontend into canonical shared assets, reuse it on Android and iOS with the existing trusted CPython bridge. Port JP-Extra segmentation, VOICEVOX AudioQuery accent-phrase planning and old WordLevel token-ID/repeat mapping. Settings adds separate frontend verification and fixed FP32 BERT data preparation, with bounded HTTPS, SHA-256, resumable model download and local tokenizer hash. No AIVMX/BERT inference or voice registration. Host native query fixture plus actual CPython tests: 15 requests per bridge. See `Docs/Next00.277.md`.

## 00.278 — MobileAivisBertInference

- Port the Foundation BERT ONNX CPU execution/phone alignment contract to a shared mobile native bridge with a pinned ORT API 17 build-header source; conditional runtime availability and settings inference test. Add local AIVMX metadata/NPY inspection and hash-addressed storage with approval, not acoustic synthesis. Host alignment and CPython metadata checks passed; official ORT header/model and mobile build/run are unverified. See `Docs/Next00.278.md`.

## 00.279 — MobileAivisAcousticExecution

- Port Foundation `StudioAivisOnnx343.RenderPrepared442` into the common mobile acoustic C bridge. Use verified local AIVMX, real BERT features, explicit tensor contracts, CPU session and PCM16 WAV. Register only after non-silent short synthesis; route through the common speech production path.
- Host fixture ORT API tests only: six new cases pass. Official API header transfer failed; target linking, real model synthesis and Dart execution are unverified. See Docs/Next00.279.md.

## 00.280 — Mobile AivisHub provisioning
- Reuse Foundation public AivisHub catalogue and native installation contract: search, license approval, bounded AIVMX download, metadata, real local short trial, atomic registration. Android/iOS mobile bridge route; existing local import and desktop worker preserved. See Docs/Next00.280.md for restrictions and verification.

## 00.281 — Mobile Teto preparation and diffusion setup cancellation
- Reuse the Foundation official UTAU bank admission and speech-like score logic via bundled CPython and VOICEVOX query. Settings chains the data and score prerequisites; the native mobile OpenUtau renderer and speech/DAW synthesis remain unconnected. Existing Linux/macOS diffusion setup now exposes cancellation through its owned job supervisor. See Docs/Next00.281.md.

## 00.282 — Teto bank recovery and desktop GPU diffusion
- Reuse the Foundation classic voicebank extraction, transient setup retry and native diffusion accelerator selection. Mobile ZIP extraction/reverification/derived-tree recovery is connected; mobile OpenUtau renderer remains unconnected. Linux Vulkan and macOS Metal are explicit separate profiles, selected only after target model generation verification; CPU remains available. Host fixture tests only; target builds and hardware inference remain unverified. See Docs/Next00.282.md.

### Next00.283 — SharedInferenceMemoryAdmission
- Port Foundation StudioInferenceMemoryR123a / StudioAiDeviceR100 admission policy and target memory probes. Shared estimated RAM ledger is wired to desktop LLM/Whisper/image jobs and mobile LLM/Whisper/VOICEVOX/BERT/AIVMX native jobs. Desktop model setup uses an exclusive gate and real-size worker preflight. Desktop LLM/Whisper cancellation connected. Host fixtures passed; Dart and target runtime unverified. Dedicated device memory and other execution routes remain outstanding. See Docs/Next00.283.md.

### Next00.284 — DesktopSpeechOpenUtauAdmission
- Extend Foundation StudioInferenceMemoryR123a / StudioOpenUtauAdmissionR141c1 to desktop VOICEVOX, AivisSpeech, Teto speech-like synthesis, and DAW OpenUtau listing/rendering. Exclusive Aivis session released on provider switch; worker checks before model launch. Teto setup probe has cooperative cancellation. See Docs/Next00.284.md. Native/mobile renderer, GPU/NPU, and target builds remain unverified or outstanding.

### Next00.285 — MobileWheelPreparationPythonAdmission
- Reuse Foundation StudioLockedWheelE11c, unchanged legacy wheel archive checks and dependency resolver, and mobile trusted CPython bridges. Settings now resolves pure py3 wheels on Android/iOS, verifies fixed PyPI metadata and SHA-256, caches and reuses the complete closure without executing package code. Desktop Python execution is mutually exclusive with other admitted AI jobs, and NumPy/PyTorch setup exposes cancellation. Mobile arbitrary code/native wheels, Windows/mobile diffusion, full GPU/NPU execution and target build verification remain outstanding. See Docs/Next00.285.md.

### Next00.286 — DesktopTorchProfiles
- Reuse unchanged Foundation dependency validation, tensor probe and custom IMAGE graph contract. Expand the pinned CPU PyTorch workflow to Windows x64, Linux ARM64 and macOS Apple Silicon in addition to Linux x64. Verify platform-specific wheels and portable paths; on Windows stage, probe in a separate owned worker, then activate after its exit, with previous-tree recovery. Only source connection is claimed for new targets; CPU native wheels, custom IMAGE and dependencies remain bounded, approval-gated and not sandboxed. See Docs/Next00.286.md.

### Next00.287 — WindowsDiffusionCpu
- Reuse Foundation NativeGeneration383 bridge and Manager VS component detection. Add Windows x64 CPU diffusion profile with fixed upstream source, static fixed zlib, separate DLL ABI probe and publication after worker exit. Share model acquisition, memory admission, basic graph and Settings; quarantine corrupted model caches on approved reinstall. Unix profiles unchanged. Host fixtures only; Windows native build and real inference unverified. See Docs/Next00.287.md.

### Next00.288 — WindowsDiffusionVulkan
- Extend the Foundation Vulkan backend and Next00.287 Windows CPU runtime with a separate Windows x64 Vulkan profile, approved same-root SDK discovery/WinGet setup, compute shader preflight, explicit CMake Vulkan dependencies and isolated backend probe. Preserve CPU selection until existing model generation admission succeeds. Linux also gains shader preflight. Eight new host fixture tests and 46 targeted existing tests passed; real Windows SDK/compiler/device and Flutter execution remain unverified. See Docs/Next00.288.md.

### Next00.289 — AndroidDiffusionCpu
- Foundation E11 Android ARM64 native CPU runtime build and APK receipt/license gate, job-local cancellation, approved resumable SD checkpoint download, RAM admission and PNG probe, common settings/direct/7-node source wiring. Nine new host tests and 54 targeted existing tests passed; actual NDK/APK, Flutter and model/device execution are unverified. See Docs/Next00.289.md.

### Next00.290 — IosDiffusionMetal
- Foundation Apple CPU/Metal framework, embedded shader build, verified pre-signing staging, explicit mobile backend selection after model generation probe, shared model cache and graph/direct routes. Eight host tests and 89 targeted regression tests passed; actual iOS build, signing, Metal inference and Flutter compilation unverified. See Docs/Next00.290.md.

### Next00.291 — AndroidDiffusionVulkan
- Reuse Foundation Android Vulkan build policy and native diffusion bridge. Separate ARM64 API 29+ Vulkan APK library with target loader, host shader/compiler gates, short Windows build path, receipt/ABI/ELF verification, common model admission and explicit GPU selection. Default auto retains CPU-only when prerequisites are missing (recorded); started Vulkan builds fail closed. 10 new host tests and 71 targeted regression tests passed; actual NDK/APK, GPU and Flutter compile remain unverified. See Docs/Next00.291.md.

## Next00.292 — HostSdkWheelPreflight

00.291 exact-base update, Manager 3.57. Android Vulkan host SDK recovery with consent, verified pure-wheel module/source syntax preflight on bundled mobile CPython (no third-party execution). See `Docs/Next00.292.md` for verification limits.

## Next00.293 — MobileTetoScoreExport

00.292 exact-base update, Manager 3.57. Mobile Teto legacy score conversion, MIDI/UST/lyrics export and verified voicebank alias candidate inspection; macOS Android Vulkan host prerequisite recovery using existing Homebrew. No mobile singing renderer or third-party Python execution added. 12 new and 51 targeted regression host tests passed. See `Docs/Next00.293.md`.

## Next00.294 — MobileTetoDawPublication

00.293 exact-base update, Manager 3.57. Mobile Teto legacy plan output, common DAW score publication, prosody controls, corrupt bank recovery. 9 new and 42 existing host unittest cases passed; Rust/Dart compilation and device placement unverified. See `Docs/Next00.294.md`.

## Next00.295 — VoicevoxScoreSynthesis

00.294 exact-base update, Manager 3.57. Common VOICEVOX talk-model score synthesis for five OS source routes, legacy desktop worker reuse, mobile native query/PCM port, DAW Opus placement and one-action setup/probe. 7 new and 56 existing host unittest cases passed; actual inference and Flutter/Dart builds unverified, complete package check timed out. See `Docs/Next00.295.md`.

## Next00.296 — AivisScoreSynthesis

00.295 exact-base update, Manager 3.57. Common Aivis talk-model F0/WSOLA score synthesis, five-OS source wiring, reuse existing owned Aivis/AIVMX sessions and common MIDI/Opus publication. 9 new and 43 existing host unittest cases passed; managed engine IPC fixture passed. Actual models, Flutter/Dart/Rust builds and real devices unverified; complete package suite not run. See `Docs/Next00.296.md`.

## Next00.297 — ScoreSessionReuse

00.296 exact-base update, Manager 3.57. Port Foundation single-session and completed-note principles to mobile VOICEVOX. Shared per-job exact note PCM reuse and bounded Aivis raw lyric cache; verified host fixture ABI reuse and managed IPC. Five new and 53 existing host unittest cases passed; six IPC assertion groups passed. Five Flutter tests unexecuted; no target builds or actual voice inference. See `Docs/Next00.297.md`.

## Next00.298 — GraphDAGBatch

00.297 exact-base update, Manager 3.57. Reuse Foundation mixed solid DAG; bounded multi-output diffusion planner and sequential native recipes. 81 host unittest cases and two standalone scripts passed; target compilation and real inference not verified. See `Docs/Next00.298.md`.

## Next00.299 — TensorMetalDAG

00.298 exact-base update, Manager 3.57. Reuse legacy tensor/DAG contracts, add explicit Apple Silicon MPS standard IMAGE and CPU tensor blend/multiple outputs. 14 new host cases passed, one actual MPS case skipped; 39 related cases and three standalone scripts passed. Target compilation and real MPS not verified. See `Docs/Next00.299.md`.

## Next00.300 — AivmxAcousticBatch

00.299 exact-base update, Manager 3.57. Port bounded acoustic groups from Foundation, retain legacy single-call ABI, wire mobile speech and score prefetch. 7 new and 76 related host/static cases passed; actual ONNX inference and target compilation unverified. See `Docs/Next00.300.md`.

## Next00.301 — BertSessionBatch

00.300 exact-base update, Manager 3.57. Extend Foundation BERT input/output contract to bounded session reuse; preserve legacy ABI; wire mobile AIVMX speech/score and Android/iOS build export gates. 8 new and 83 related host/static tests passed. Real model inference and target compilation unverified. See `Docs/Next00.301.md`.

## Next00.302 — WindowsCudaDiffusion

00.301 exact-base update, Manager 3.57. Windows x64 CUDA SD profile, SDK acquisition/probe, explicit GPU placement, NVML VRAM admission and isolated repair. 10 new and 106 related host/static cases passed; actual MSVC/CUDA, model inference and target compilation unverified. See `Docs/Next00.302.md`.

## Next00.303 — CudaMemoryRecovery

00.302 exact-base update, Manager 3.57. Dedicated VRAM admission for Windows CUDA image jobs, GUI estimated reservation display, and restartable CUDA repair rollback. 10 new and 92 related host/static tests passed; actual Windows NVML, target compilation and GPU inference unverified. See `Docs/Next00.303.md`.

## Next00.304 — LlmCudaAdmissionRecovery

00.303 exact-base update, Manager 3.57. Windows LLM CUDA shared dedicated VRAM admission, conservative exclusive Vulkan admission, worker route revalidation, bounded desktop GGUF download retry and corrupt model recovery. 12 new and 87 related host/static tests passed, plus 5 integration-script checkpoints; target compilation and actual GPU inference unverified. See `Docs/Next00.304.md`.

## Next00.305 — SharedTransferRecovery

00.304 exact-base update, Manager 3.57. Port Foundation SetupRecovery445 bounded transport retry to seven bundled mobile setup modules, verified replacement with rollback for five model downloaders, and desktop Whisper retry/repair. 10 new host/static tests, 119 related unittest cases, and 11 checkpoints in two standalone integration scripts passed. Four new Dart tests not run; no target builds or real downloads/inference. See `Docs/Next00.305.md`.

## Next00.306 — SelectedImageGraph

00.305 exact-base update, Manager 3.57. Reuse Foundation mixed DAG planner, AVSLoadImage contract, RGB rounding and PNG encoding for selected-image branching/invert/blend and up to four outputs. Shared file picker and setup probes, bounded 2 MiB worker replies, mobile RAM admission. Eight new host cases, 74 related unittest cases passed (one MPS skip), four standalone integration scripts passed. No target builds. See `Docs/Next00.306.md`.

## Next00.307 — SelectedTensorGraph

00.306 exact-base update, Manager 3.57. Reuse Foundation IMAGE contract for selected-image NumPy/PyTorch CPU and explicit Apple Silicon MPS tensor graphs, strict input validation and exact RGB reference comparison, shared picker and install probes. 11 new and 73 related unittest cases passed (one MPS skip each); two standalone private CPython integrations passed. No target builds. See `Docs/Next00.307.md`.

## Next00.308 — BoundedHighResolutionRgb

00.307 exact-base update, Manager 3.57. Reuse Foundation RGB planner, PNG encoding and rounding for 1024px selected images with independent aggregate pixel budgets, common size selector, bounded 5 MiB replies and memory-conscious buffers, extended setup probes. 9 new and 93 related unittest cases passed (two MPS skips); two standalone scripts passed. Target builds unverified. See `Docs/Next00.308.md`.

## Next00.309 — BoundedHighResolutionTensor

00.308 exact-base update, Manager 3.57. Reuse Foundation IMAGE and DAG contracts for 1024px standard NumPy/PyTorch CPU and explicit MPS graphs, aggregate source/output budgets, shared size selector, bounded buffers and HD setup probe. 7 new and 72 related unittest cases passed (three actual MPS skips total); two private CPython integration scripts passed. Target builds unverified. See `Docs/Next00.309.md`.

## Next00.310 — AndroidFixedPureWheelProbe

00.309 exact-base update, Manager 3.57. Android fixed six/idna pure-wheel acquisition and approved import/function probe, separate hash-verified cache, legacy import origin check, cleanup and RAM admission; generic wheel execution and iOS downloaded code remain disabled. 10 new and 43 related unittest cases passed; desktop isolated CPython integration passed. Repacked installed sources and host-only capability/pin overrides for tests, no official archive download or target builds. See `Docs/Next00.310.md`.

### Next 00.311 mobile OpenUtau preparation

See [Docs/Next00.311.md](Docs/Next00.311.md). Actual Foundation Core host/renderer and pinned Worldline build scripts restored; isolated mobile SDK preparation, bank and score admission, managed job API and C ABI contract. Mobile Flutter runtime hosting and actual synthesis remain incomplete. No existing app build/runtime behavior is enabled or replaced.

### Next00.312 — MobileOpenUtauHostConnection

Optional iOS NativeAOT candidate and ABI311 common mobile DAW/official-bank setup connection. Requires real macOS/Xcode/.NET build and device synthesis verification; Android managed host not yet bundled. See `Docs/Next00.312.md`.

### Next00.313
Experimental Android Bionic NativeAOT OpenUtau host build/verified APK attachment path (opt-in Linux x64 build host, not runtime-certified); shared mobile singer-bank repair interruption recovery. See `Docs/Next00.313.md`. Existing ABI 311 and old renderer preserved. No automatic Manager/Windows WSL integration and no real mobile synthesis verified.

## Next00.314
Mobile Teto speech-like production adapter through existing WORLDLINE ABI311, Foundation prosody/partition/PCM gain port. See Docs/Next00.314.md. Candidate host build and real synthesis remain unverified.

## Next00.315
Normal-build mobile OpenUtau candidate routing (auto/disabled/required), existing Linux/WSL/macOS SDK preflight, verified Linux-to-Windows Android candidate transfer and publish diagnostics, iOS attachment identity and candidate packaging report. Missing prerequisites are logged; started build failures stop. No actual AOT or device synthesis verified and missing host SDK installation remains incomplete. See Docs/Next00.315.md.

## Next00.316
Verified local mobile OpenUtau candidate reuse keyed by known source and toolchain identity, immutable staged publication, revalidation on copy, portable Manager/WSL cache and persistent pinned Worldline dependency archives. The original renderer and ABI remain unchanged; no real mobile synthesis or missing-SDK automatic install is certified. See `Docs/Next00.316.md`.

### Next00.317 — MobileOpenUtauAotSource
Shared neutral source-project AOT build, fixed built-in phonemizer constructor registry, no dynamic plugin loading in candidate, direct native Worldline link, separate managed and native diagnostics. See Docs/Next00.317.md. Actual SDK/target compile remains blocked in this host; not runtime certified.

- Next00.318: real managed entry/Core/Builtin compiler gate before Worldline build; independent SDK diagnostic. See Docs/Next00.318.md. Actual .NET compiler unavailable here.

### Next00.319 — MobileOpenUtauAotModels

Second targeted completion round: direct official Core model construction for AVS-generated scores, private preferences/presets source-generated JSON metadata, singleton constructor trim annotation and real managed model probe gate. Actual .NET SDK missing here; native compilation and singing remain unverified. See Docs/Next00.319.md.

### 00.320
Final targeted mobile OpenUtau round: app-owned Bionic OpenSSL 3.5.10 source construction and validation, dependency receipts and device crypto gate. Actual NativeAOT build and WORLDLINE synthesis remain unverified because SDK/network unavailable. See Docs/Next00.320.md.

## Next00.321 — Common Dart startup hotfix
The reported 00.320 Windows launch stops at the actual common Dart analysis gate: `generation_docks.dart:159:3` missing identifier and expected `:`. Restore the missing `:null` false branch of the transcription button. Preserve all previous guard conditions, setup, and stale-selection checks. No platform-specific GUI change or analyzer bypass. See Docs/Next00.321.md.

### Next00.322
Unified environment setup, local GGUF/safetensors import, advisory inference memory estimates. See Docs/Next00.322.md for scope and verification.

## 00.380 — Native shared texture export

Windows D3D12 / Linux Vulkan opaque FD / Android AHardwareBuffer export candidates and additive shared-frame C ABI. See [GPU sharing contract and verification limits](Docs/gpu-native-shared-00.380.md). Apply the exact-base 379→380 ZIP via Universal Manager 3.57+ ZIP update (auto-detect). Existing preview unchanged; Flutter native texture consumer and GPU codec connections remain pending.

## 00.381 — GPU preview and decoder connection

Apple Flutter IOSurface/BGRA preview and native AVFoundation input, Android AHardwareBuffer-to-SurfaceProducer candidate, opt-in Windows D3D shared texture candidate, and bounded parallel lookahead. Linux keeps the existing preview; all native GPU paths require target build/device verification. See [scope and limitations](Docs/gpu-preview-00.381.md). Apply the exact-base 380→381 ZIP with Universal Manager ZIP update (auto-detect).

## 00.382 — GPU encode and UHD output

iOS VideoToolbox IOSurface and Android MediaCodec recordable Surface input candidates in explicit hardware mode, existing HEVC/AV1 recording and publication contracts retained, 8K UHD offline PNG and desktop HEVC preset with GPU admission. No blanket zero-copy or all-OS native verification claim. See [scope and remaining work](Docs/gpu-output-00.382.md). Apply the exact-base 381→382 ZIP via Universal Manager ZIP update (auto-detect).

## 00.383 — PhotoCraft Image Workspace
- PhotoCraft-style image-editing dock, normal tool rail, overlapping folder canvas and complete play view, common timeline. Exact-stock layout migration only.
- Composite screen paint uses separate transparent PNG, explicit batch commit to front normal image placement, shared brush controls and revision/time validation. Existing image canvas folder editing remains separate.
- Direct brightness/contrast/saturation/inversion on selected folder image, new PNG and common Undo/Redo. This is a partial implementation, not full PhotoCraft parity or a second document model. See Docs/photocraft-00.383.md.
- Native SDK builds and GPU/device runtime not verified.

## 00.384 — Direct Material Paint & PhotoCraft Tone
00.383の新規透明クリップ生成を廃止し、プレイビュー最前面素材への直接描画に変更。画像原寸、動画ソース時刻区間、単体正投影AVSMのUV材質編集。PhotoCraftのRGB8カーブ・レベル・ヒストグラム・矩形/楕円補正範囲を追加。詳細な対応条件・未検証事項は `Docs/photocraft-00.384.md`。

## 00.385 — Windows Link Fix & PhotoCraft Selection / Mask
- Fix reported LNK2019/LNK1120 by explicitly linking `flutter_wrapper_plugin` in Windows runner generation. No SDK reinstall or experimental GPU feature removal. Manager 3.57 runner cache key already includes adapter source.
- PhotoCraft selection/mask tab: rectangle, ellipse, lasso, inverse, feather, brightness/contrast and source-alpha mask. One re-editable effect per placement; source and cache references saved in normal image asset metadata, copy-on-write and common undo. Toggle, remove, flatten; direct paint requires removing/flattening effect first. Not a full adjustment stack. See `Docs/photocraft-00.385.md`.
- Mock CMake link and independent reference tests passed. Actual Flutter/MSVC/Rust compile and device operation pending. Exact-base 384→385, Manager unchanged.

## 00.386 — PhotoCraft Workspace Chrome
- One-time migration of the image workspace only, with old layout backed up; new default uses a full Home screen, then a compact tool rail, shared canvas/play-view slot and right inspector/layers. Timeline and pool remain available through Window.
- New/Open creates an ordinary folder plus image layer atomically, uses native document dimensions and existing project history. PhotoCraft-inspired menu, tool options and supported shortcuts; disabled tools are not presented as operational. See `Docs/photocraft-00.386.md` for limits.
- Exact-base 385→386. Manager unchanged; target SDK and device verification pending.

## 00.387 — PhotoCraft Canvas Interaction

00.386 exact-base update. Main canvas marquee/ellipse/lasso, brush/eraser clipping, selected-pixel deletion, hand/zoom, selection shortcuts and context menu, marquee flyout, layer context and same-lane sibling image reorder (one Core transaction). Non-brush modes cannot paint in Play View. No workspace reset. See `Docs/photocraft-00.387.md` for reference source, constraints and verification scope. Native SDK/real device tests are pending; not full Photoshop compatibility.


## 00.388 — PhotoCraft Classic Gradient & Bucket

# Next00.388 — PhotoCraftClassicGradientBucket

Exact-base 387→388. Reference: supplied PhotoCraft `crates/ui-egui/src/panels/toolbar.rs` (Gradient/PaintBucket group), `tools/gradient_ui/tool.rs` (classic paint drag, 4-point threshold, 45° snap). Implement the classic raster mode, not the default live gradient fill layer. No third-party source copied verbatim.

- G recalls last group tool, Shift+G toggles, secondary click or long press opens its flyout. D resets foreground/background to black/white; X exchanges them. Background color configurable.
- Classic linear/radial gradient: drag previews the pixels, Shift snaps to 45°, release commits to the active native-resolution image, selection is respected; zero-length or <4 logical screen pixels does nothing. Foreground/background or foreground/transparent, reverse and opacity. No live fill layer, arbitrary stops, angular/reflected/diamond mode, or on-canvas handle re-editing yet.
- Bucket: active-layer RGBA seed comparison per channel, four-connected or global, tolerance 0–255, opacity and binary selection mask. Runs on isolate, uses existing image-save transaction and source/revision checks. Does not sample merged layers or support pattern fill; large images can require substantial temporary RAM (queue, visited, source, output, mask). No native file overwrite. No new timeline clip. Canvas-only; not applied to play-view direct painting.
- Existing direct material painting retained. Move/free transform/crop not implemented in this revision; avoid enabling placeholder tools as paint. Existing non-destructive effects must be flattened/disabled before pixel edit per 387 contract.

Validation: 15 static source connection checks, 1,000 independent Python reference fixtures (not Dart execution), previous PhotoCraft 383–387 Python tests. Added actual Dart unit/widget tests, unexecuted because Flutter/Dart SDK unavailable. No real OS compilation or UI/runtime verification. Package validated by Manager next_series apply and exact-base rejection.

## 00.389 — PhotoCraft Move & Transform

V whole-layer move, alpha-thumbnail Auto-Select, transform controls and Ctrl+T basic modal affine transform. Direct unanimated image layers only; shared Core transform transaction and inverse source-coordinate painting. See `Docs/photocraft-00.389.md` for restrictions, reference sources and test scope. Exact-base 388→389, Manager unchanged. No claim of full PhotoCraft interaction parity or native build success.


# Next00.390 — PhotoCraft Sampled Retouch

Exact-base 389→390, Manager unchanged. PhotoCraft references from supplied source: `crates/ui-egui/src/panels/toolbar.rs` (TOOL_SECTIONS), `canvas/tools/retouch.rs` (SourceTool Alt-primary click, excludes Ctrl+Alt), `tools/retouch_ui/bar/heal.rs` (Aligned, Current Layer sampling), `crates/engine-paint/src/cmd/retouch_cmds/heal.rs` (Normal vs Replace, immutable pre-stroke source, gradient-domain solve).

- S Clone Stamp and J sampled Healing Brush, same slots as upstream; right-click/long-press groups preserve upstream ordering. Unsupported group members are disabled. J selects sampled Healing directly instead of the unimplemented default Spot Healing. Alt-click samples current image; touch users can explicitly arm sample picking. Source is scoped to layer/project; alignment defaults Clone on / Healing off, with normalized source offset across successive commits. Original source image is sampled before each stroke, never progressively from its own writes.
- Brush footprint (including pressure and selection) rasterized at source resolution; source-over straight RGBA in Dart isolate. Preview shows source/destination guide only; pixels update at release and commit via existing saveLayer callback, using common history and revision guards. No changes to timeline, independent clips, or direct play-view painting. Current layer only; no composite or cross-layer sampling, flow/hardness controls, live pixel preview, pattern stamp or spot healing.
- Healing Normal: bounded 64-iteration harmonic color correction over the sampled brush domain using destination boundary differences. This is an approximation of the upstream gradient-domain solve, not a port of the exact solver; source alpha participates in compositing, invalid/transparent source is skipped. Replace uses direct sampling. Normal bounding box limited to 512 Ki pixels to avoid unbounded compute, existing image limits remain. No mixed-gradient/advanced modes.
- Crop (whole document), selected-pixel clipboard/move, layer merging/multiselect, and pinch remain unimplemented. No fake crop of only the active layer.
- Validation: 18 static integration checks, 1,000 alpha and 100 harmonic-boundary independent fixtures, prior 383–389 reference scripts passed. Added actual Dart unit fixtures, not executed (no Dart/Flutter SDK); Windows link test is mock C++ only. Native build and 5 OS runtime are unverified.


# Next00.391 — PhotoCraft Pixel Clipboard & Touch

Exact-base 390→391. Manager unchanged. References: supplied PhotoCraft `crates/ui-egui/src/app/clipboard.rs` for internal/OS clipboard distinction and explicit paste; `canvas/tools/crop.rs` for whole-document crop mapping. No isolated crop substitute.

- Ctrl/Cmd+C/X/V in the focused image canvas, Edit menu and canvas context menu route to a project-session pixel clipboard, never the timeline clipboard. Source RGBA8 selection mask (rect/ellipse/lasso/inverse), transparent holes, and alpha are preserved. No selection copies/cuts the full active image. Cut saves a replacement layer using existing revision checks before replacing the clipboard. Paste centers the cropped pixel bounds without scaling in a new document-size transparent image layer via the ordinary add_image_layer operation; legacy folders use 960x540. Rejects clipboard larger than target document rather than silently losing pixels. Placement uses the existing folder lane/time, not guaranteed above other lanes. OS clipboard synchronization, paste in place, copy merged, and cross-project clipboard are not implemented.
- V drag within active selection translates selected pixels in source coordinates, integer-pixel offset, Shift constrains axes; live canvas preview, immutable pre-move source, source-over into cleared layer, commit via existing replace_image_layer and Undo/Redo. Source pixels moved outside layer bounds are clipped. Inverted selection is cleared after move, ordinary selection follows. Selected-pixel scale/rotation and floating selection are not implemented. Layer transform path remains when no selection exists.
- Two-touch pinch / pan in image canvas using initial midpoint anchor and zoom clamp 1–8 relative to fit. Cancels uncommitted pointer strokes/gestures, suppresses all remaining touch events until release; no stylus-as-finger handling. Does not interrupt free transform or asynchronous edits. Immediate click tools can commit before a second touch; no new touch OS-specific adapters. Runtime touch behavior unverified.
- Crop, layer multi-selection/merge, remaining PhotoCraft tools, system clipboard, PSD, true document-space compositing and direct play-view material coverage remain open. No change to direct play-view paint or dock defaults. No complete Photoshop compatibility claim.
- 16 static checks, 1000 independent reference cases each for alpha conservation, centered paste and pinch anchor; previous 383–390 reference scripts and 381 GPU checks passed (including mock Windows link). Added Dart unit tests, not run because SDK unavailable; no full build or device test.

# Next00.392 — PhotoCraft Document Crop & Layer Operations

C document crop frame with eight handles, thirds/shield, apply/cancel; all direct static raster layers including hidden are processed at the same native document rectangle and committed atomically with new folder dimensions. Real shared Ctrl/Cmd/Shift/touch layer selection, node lock/unlock and normal RGBA merge selected/visible (strict scope/time/transform/format restrictions), shared undo and original asset preservation. Crop bakes spatial transforms; no non-destructive crop or advanced preset/straighten/perspective features. Merge is CPU/synchronous and bounded. No changes to play-view direct paint or workspace layout. See `Docs/photocraft-00.392.md` for explicit restrictions and validation; Rust/Flutter builds and runtime not verified.


# Next00.393 — PhotoCraft Effect Stack & Filters

Exact-base 392→393; Manager unchanged. Supplied PhotoCraft sources: `crates/algo/src/blur.rs` (normalized separable Gaussian and premultiplication), `sharpen.rs`, `sharpen/exact.rs` (thresholded unsharp), `noise.rs` (coordinate-stable noise, uniform/Gaussian and mono), `crates/ui-egui/src/menu_catalog.rs` (Filter/Blur/Gaussian Blur, Noise/Add Noise, Sharpen/Unsharp Mask). RGB8 Dart implementation uses related algorithms but not the exact PhotoCraft solver, subpixel Gaussian correction, full parameter ranges or dialog implementation. Existing third-party license copies retained.

- Existing `photo_effect_385` asset record and set/state commands preserved; legacy single recipe reads unchanged. Ordered recipe stack, up to eight non-nested stages, Rust validation and existing revision checks, original image retained; regenerate composite raster from original, normal preview/export path, whole-stack toggle/remove/flatten and Undo/Redo. UI selects, adds, deletes, reorders, edits stages; strength zero bypasses individual effects. This is an image-attached cached effect stack, NOT independent adjustment layers affecting lower layers, nor live GPU adjustment rendering. Direct editing still requires remove or flatten. Existing tone/levels editor remains separate. No new OS adapter or dock layout.
- Filter menu has real submenu navigation for Gaussian Blur, Add Noise and Unsharp Mask, routed to the right-side effect editor with current selection when available. Not PhotoCraft modal dialog parity. Radius 0.5–10 px, amount 0–100%, threshold 0–255, monochrome/uniform/Gaussian noise, selection and strength. Edge-clamped premultiplied separable Gaussian, thresholded unsharp preserves alpha, deterministic noise leaves alpha intact. Blur/sharpen limited to 8 Mi pixels, existing overall source limits apply; no silent full-size downsampling. CPU isolate, may be slow on large images. Preview radius scales with preview size; noise texture is approximate in reduced preview. No independent live canvas filter preview before save.
- Mask direct brush editing, independent adjustment layers, pixel free transform, layer styles, smart objects, PSD, full filter catalog and material direct paint coverage remain open.
- 29 static integration checks and 600 independent kernel/alpha/separability fixtures passed, 383–392 PhotoCraft reference scripts and five GPU preview checks passed. Full package_checks.py still stops at pre-existing line 60 exact-string assertion in image_canvas.dart (also present in 392). New Dart and Rust tests added, not executed: Flutter/Rust SDKs unavailable. No native build/device test or complete parity claim.


# Next00.394 — PhotoCraft Layer Styles & Mask Brush

Exact-base 393→394. Re-editable RGB8 stroke, inner/outer glow, drop shadow, color overlay, Layer > Layer Style menu and layer context menu. Normal blend only, fixed source rectangle and eight-stage stack; exterior effects clipped at image boundaries. Black/white mask brush in the effect preview with normalized stored dabs and original alpha retention, not direct central-canvas editing. Existing revision checks and shared Undo/Redo. Reference source and limitations in `Docs/photocraft-00.394.md`. No independent adjustment layer, full Photoshop style compositing, GPU acceleration, PSD or play-view changes. 31 static checks and 1300 independent reference cases passed, prior PhotoCraft/GPU references passed; actual Dart/Rust/OS builds unverified.


# Next00.395 — PhotoCraft Canvas Mask & Inner Shadow

Exact-base 394→395; Manager unchanged. Supplied PhotoCraft reference: `crates/ui-egui/src/panels/layers_mask_menu_tests.rs` (mask thumbnail menu order and groups), `layers_vector_mask_click_tests.rs` (thumbnail part selection and pixel versus mask targets), `crates/compose/src/effects/inner_shadow_anti_alias_tests.rs` (alpha-based inner shadow edge profile). This is a limited common AVS implementation, not the PhotoCraft native document engine or pixel-perfect parity.

- Real image and mask thumbnails are separately selectable. Mask menu or thumbnail targets the first mask of the image-attached recipe stack; an absent mask starts white on first stroke. Brush B in mask target, D/X black/white and swap, opacity and normalized pressure-dependent radius, mouse and touch, inverse placement transform and zoom, source-normalized dabs; second touch cancels pending stroke. Cursor shown during stroke, full-resolution recalculation on release, not live per-pixel preview. Image thumbnail exits mask target, and mask tool cannot activate composite direct paint. Target and revision changes guarded by existing host save, original source and history preserved. Layer mask thumbnail menu mirrors reference order; delete first mask while retaining other effects, toggle only for mask strength 0 or 1, mask options. Selection load/apply/edge commands remain disabled. Preview thumbnail is reduced coverage (not pixel-perfect aspect). No mask editing with active canvas selection or disabled whole effect stack. Existing 2048-dab, 8-stage, CPU processing budgets apply; no silent truncation. Mask thumbnail represents first mask only.
- Inner shadow added to normal layer style menu and existing effect editor, using shifted complementary blurred alpha and preserving source alpha. Color/angle/distance/size/strength supported, normal blend only, no PhotoCraft exact contour/anti-alias/noise/choke parity.
- Independent adjustment layers, independent gradient fill layers, smart objects, PSD and selected-pixel free transform remain open. No change to adapters, timeline or direct play-view material paint.
- 31 static connection checks, 1500 independent numerical fixtures, all 383–394 PhotoCraft reference scripts and 5 GPU preview static tests passed. Full package_checks.py stops at the same line 60 assertion in both 394 and 395; later checks not reached. New Dart tests not run, no SDK/native build/device test.

## 00.396 — PhotoCraft Live Gradient Layers
- レイヤー → 新規塗りつぶしレイヤー → グラデーション：通常フォルダ内に原画像・描画済みPNG・再編集可能なレシピを原子的に追加。サムネイルのダブルクリック、右クリックから再編集。レイヤースタイルのグラデーションオーバーレイも追加し、元アルファと選択範囲を保持する。
- 線形・円形・角度・反射・菱形、2色・終了色不透明度・角度・比率・中心移動・逆方向・強度。PhotoCraft参照のRGB8限定実装であり、複数ストップ・キャンバス上のライブハンドル・独立調整レイヤー・スマートオブジェクト・PSDは未完成。既存全5OS共通GUI・Core・素材直接描画契約を維持。
- 検証と制約は `Docs/photocraft-00.396.md`。SDKなしのため実コンパイル・実機未検証。全体静的検査は基底と同じ既存アサーションに停止。


# Next00.397 — PhotoCraft PSD Raster Documents

Exact-base 396→397; Manager unchanged. Reference: supplied PhotoCraft `book/src/formats/psd-psb.md`, `crates/io/src/psd_import.rs` (`apply_common`), `crates/io/src/psd_export/merged.rs` (white-matted merged compatibility image), `crates/ui-egui/src/menu_catalog.rs` (File Open / Save As). PhotoCraft uses craft-psd; AVS adds a separate limited Rust RGB8 codec, not a full port of that library.

- File Open (Ctrl/Cmd+O) admits supported PSD v1 RGB8 normal raster documents. Core reads layer records, channel lengths, raw / PackBits row compression, names (Pascal Latin-1 fallback and Unicode `luni`), alpha, visibility, opacity and in-canvas offset bounds. It creates document-sized transparent PNG layers in an ordinary image folder, inserting PSD records back-to-front. The import is one project edit with Undo/Redo; a failed GUI import removes its staging directory and leaves project unchanged. Original staged PSD remains as a file in that directory, not an editable smart-object link. Flat RGB without extra channels can open as a background. No flattening fallback on unsupported layered content. ICC / resources / document metadata not preserved; explicit GUI notice. Only PSD v1 normal direct raster layers; masks, locked/special layers, clipping, nested groups, off-canvas content, unknown layer feature tags, ZIP compression, PSB, indexed/CMYK/16/32-bit and extra channels not supported. Some otherwise ordinary third-party PSDs contain extra tags and will be refused. No compatibility claim for arbitrary PhotoCraft/Photoshop files. Aggregate document-sized layer pixel budget 32 Mi pixels, 32 layers, 8192 px per edge, input file 128 MiB and existing PNG limits.
- File Save As (PSD) Ctrl/Cmd+Shift+S exports normal untransformed document-sized PNG layers of full document duration, including hidden layers, Unicode names, opacity and straight alpha, raw channel compression, and a white-matted merged compatibility image with alpha when needed. It refuses effects, masks, unsupported layer types, transforms, animated/time-mismatched layers and locks rather than dropping data. Desktop save dialog, mobile app exports directory; no overwrite of existing file. Export is a separate read-only Core query (does not replace project snapshot or change revision); AVS project save remains Ctrl/Cmd+S. No new dependency or OS-specific editor. Import/export run synchronously in Core and may temporarily block UI; memory usage includes decoded layer images and serialization buffers. External profile handling, source-native document layer bounds, and actual Photoshop/PhotoCraft round-trip not verified.
- 36 static integration assertions, two independent generated PSD fixture files verified by Pillow (raw/RLE, merged size/color, layer records/order and bounds), 15 PhotoCraft reference scripts (383–397), 5 GPU preview static checks passed. Rust tests for codec round-trip/truncation, PackBits, offset fixtures, engine import/export/undo are added but not run. No Rust/Flutter toolchain or OS native build/device test. Full package_checks.py still stops at the same existing line 60 assertion as 396; later checks not run.
- Smart objects, independent adjustment layers, selected-pixel free transform, multi-stop and live gradient handles, bevel, live mask preview remain open. No modifications to play-view direct material paint, common timeline model, or OS adapters.

# Next00.398 — Embedded Raster Smart Objects

Exact-base 397→398, Manager unchanged. PhotoCraft's Smart Objects menu order and embedded single-raster semantics are referenced. Convert an ordinary PNG to a managed immutable PNG source with SHA-256 and native dimensions, independently copy, replace with same-size PNG, export bytes to a new file, reset static transform while retaining blend/opacity, or convert to a normal layer. These are shared Rust commands with placement detachment, undo/redo and guarded Flutter menu callbacks; transform uses the existing normal compositor. Direct pixel edits/effects/crop/merge/PSD export are refused until converted to layers. No nested content editing, linked sources, smart filters, arbitrary-size replacement, PSD smart-object support or independent adjustment layer. See Docs/photocraft-00.398.md. Static and independent fixture checks passed; full package static checks now progress to the modeling-dock assertion, Rust/Flutter tests and builds remain unexecuted.

## Next 00.399 — PhotoCraft split gradient stops

Independent color/opacity stop rows for gradient fill and overlay, 16 stops per row, original two-stop compatibility. See `Docs/photocraft-00.399.md` for implementation, limits and verification.

### Next00.400 — PhotoCraft isolated document compositing
Opt-in Normal/Pass Through folder composition, bounded reusable premultiplied GPU intermediate canvases, nested scope propagation to preview/export and image-canvas layer isolation. See `Docs/photocraft-00.400.md`. Independent adjustment-layer content remains pending; no native build or runtime verification claimed.

### Next 00.401 — Independent document adjustment layers

Adds independent document-scoped brightness/contrast, saturation and invert adjustment placements using the isolated GPU group buffer and matching canvas color matrices. Enable Normal (isolated) on an image document before adding via Layer → New Adjustment Layer. See `Docs/photocraft-00.401.md` for scope, limits and verification.

### Next00.402-PhotoCraftAdvancedAdjustmentLayers
Independent RGB Levels and Curves: input/output levels and midtone gamma, two movable interior curve points with natural cubic interpolation, isolated lower-layer GPU correction and Flutter runtime shader. See `Docs/photocraft-00.402.md` for limits and test status.

### Next00.403 — PhotoCraft Independent Color Adjustments
Adds independent Hue/Saturation/Lightness, Exposure, Black & White, Posterize and Threshold to the existing isolated document compositor. Preserves old saturation recipes. See [00.403 notes](Docs/photocraft-00.403.md) for RGB8 limits and verification scope.

### Next00.404 — PhotoCraft adjustment layer masks
- Embedded 128×72 grayscale masks for independent adjustment layers; mask density/enable, brush dialog, layer thumbnail and context actions; shared GPU/Flutter lower-prefix composite, history and canonical persistence. See Docs/photocraft-00.404.md. Native tests not executed.

### Next00.405 — PhotoCraft clipping masks
- Adds revision-checked same-document clipping chains for normal static raster and independent adjustment layers, with shared GPU source-atop alpha preservation, canvas projection, menu/shortcut/Alt-click/Properties controls and base indicators. See `Docs/photocraft-00.405.md` for restrictions and verification. Exact-base 00.404→00.405; native compilation pending.


## 00.406 — PhotoCraft high-resolution adjustment masks

512×288 adjustment masks and central-canvas mask painting; see [implementation and limits](Docs/photocraft-00.406.md).

## 00.407 — PhotoCraft selected-pixel free transform

Selected-pixel Ctrl/Cmd+T with a native-resolution lifted image, selection-frame handles and atomic copy-on-write PNG confirmation. See [implementation and limits](Docs/photocraft-00.407.md).

## Next00.408 — PhotoCraft Embedded Contents Editing

Single-raster smart object contents editing reuses the shared canvas and tool rail in a private modal session, with local Undo/Redo and one revision-checked parent replacement on save. See [implementation notes](Docs/photocraft-00.408.md). Native build/runtime unverified.

## Next00.409 — PhotoCraft clipping-aware hit routing

Base-placement alpha gates clipped-image direct paint and image canvas Move auto-selection; bilinear alpha lookup. See [implementation and limitations](Docs/photocraft-00.409.md). Native runtime unverified.

### Next00.410 — PhotoCraft RGB Channel Adjustments

Independent Levels and Curves now save RGB master plus Red/Green/Blue parameters, channel-first quantized composition, and independent mask/opacity. See [implementation and limitations](Docs/photocraft-00.410.md). Native build/runtime verification pending.

### Next 00.411 — PhotoCraft editable curve points

Independent RGB/master curve layers support 2–16 control points per channel, natural spline LUT composition, and point editing. See `Docs/photocraft-00.411.md`. Runtime unverified.

### Next00.412-PhotoCraftAdvancedColorAdjustments
Independent Color Balance (nine tonal-range sliders, Preserve Luminosity, RGB LUT) and explicitly legacy sRGB Vibrance/Saturation, using existing mask/clipping and revision-guarded commands. See `Docs/photocraft-00.412.md`; modern measured LUT and temperature/tint remain unimplemented. Runtime not verified.

### Next00.413 — PhotoCraft Gradient Map & Channel Mixer
Independent RGB8 Gradient Map (2–5 color stops, reverse, shared stop editor) and Channel Mixer (3 output rows, signed percentages, constant, monochrome) in common GPU/canvas composition; masks and clipping retained. See `Docs/photocraft-00.413.md` for constraints and test scope. Native compilation and runtime verification pending.

### Next00.414 — PhotoCraft Photo Filter & Selective Color
Independent RGB8 Photo Filter (custom color, density, Preserve Luminosity) and Selective Color (nine ranges, four signed CMYK controls, relative/absolute) in the common GPU and canvas adjustment path. Existing masks, clipping and history retained. See `Docs/photocraft-00.414.md`; Color Lookup/3D LUT remains unimplemented. Native compilation and runtime verification pending.

### Next00.415 — PhotoCraft Color Lookup

Independent Color Lookup adjustment, embedded RGB8 `.cube` (2–33 grid points), tetrahedral / trilinear interpolation, shared GPU and Flutter canvas rendering, mask and clipping integration. See [implementation notes](Docs/photocraft-00.415.md). This completes basic menu coverage of all 16 PhotoCraft adjustment-layer entries; not full compatibility. Native build and device verification pending.

### Next00.416 — Selected Pixel Bicubic Transform
Selected-pixel Free Transform commit now uses PhotoCraft's Keys cubic kernel (a=-0.75), premultiplied alpha, source-resolution inverse affine sampling in a worker, and existing save/Undo routing. Interactive preview remains bilinear. See `Docs/photocraft-00.416.md` for limits and verification.

### Next00.417 — PhotoCraft Live Mask & Adjustment Preview

Central canvas adjustment-mask strokes preview via the same recipe/mask composite during drag; RGB8 foreground-to-gray conversion follows PhotoCraft's flat mask rule. Existing independent adjustment settings dialogs now preview transient scoped recipes, with cancellation and one confirmed Core edit. Existing raster masks and new-layer-before-creation preview remain commit-only. See [00.417 implementation and limits](Docs/photocraft-00.417.md).

### Next00.418 — PhotoCraft Smooth Inner Bevel & Style Preview

- Smooth inner bevel in the existing non-destructive effect stack, with depth, direction, size, soften, local light angle/altitude, independent highlight/shadow color and opacity. Source alpha preserved; legacy recipes remain readable.
- Coalesced single-worker local effect preview and preview toggle. Outer bevel, emboss, chisel, contour, texture, global light and central canvas style preview remain outstanding.
- Details and limitations: [Docs/photocraft-00.418.md](Docs/photocraft-00.418.md). Rust/Flutter compilation and device tests not run.

### Next00.419 — PhotoCraft Smooth Bevel Variants & Selected-Pixel Reflection

Smooth outer bevel, emboss and pillow emboss within source image bounds; selected-pixel horizontal/vertical reflection in Free Transform. Legacy inner recipes unchanged, existing non-destructive effect and raster commit paths reused. See [implementation and limits](Docs/photocraft-00.419.md). Native SDK/device validation pending.

### Next00.420 — PhotoCraft live linear gradient / raster mask preview
- Canvas endpoint and line translation handles for linear gradient fill; preserves other effects and original color/opacity stops.
- Coalesced, selected-placement-only raster mask preview using the existing effect worker (640-pixel preview side); full-resolution commit remains unchanged.
- See `Docs/photocraft-00.420.md` for scope, limitations and tests. Runtime builds not verified.

### Next00.421 — PhotoCraft canvas layer-style preview

See [implementation, scope and validation](Docs/photocraft-00.421.md).

- Next00.422: live handles for all five gradient fill shapes and direct color/opacity stop position drags (except angle); see `Docs/photocraft-00.422.md`.

- Next00.423: Chisel Hard/Soft bevel techniques using distance-field facets and the existing effect pipeline; see `Docs/photocraft-00.423.md`. Native validation pending.

## Next 00.424 — Launch recovery
Fix Dart conditional decimal literals and stage/verify shader inputs for full builds. Manager 3.58 required for incremental launch shader staging.

## Next00.668 — Niji GPU Curve Transport
Common GPU vertex shader for checked non-rigid static Bezier/Spline Path transport, including curve length changes. The canonical CPU pose and fallback remain intact. See `Docs/niji-path-00.668.md` for scope and validation. No hardware or speed claim.

## Next00.669 — Niji Dart Compile Hotfix
Fix the four root sites of the 48 unique analyzer diagnostics reported on 00.667 and 00.668. Preserve 00.668 GPU curve transport. See `Docs/niji-00.669-hotfix.md`.

## Next00.670 — Niji Viewport Interaction
NijiGenerate source-guided viewport tools/options and bottom camera controls. See `Docs/niji-00.670-viewport.md`.

## Next00.671 — Niji Nested Path / Auto-Physics
Bounded static nested Path transport, manually selected material physics profiles with pinned triangles, and no-model viewport / Resources layout improvements. See `Docs/niji-00.671-workspace.md` for limitations and verification.

## Next00.674 — Niji GPU Grid Propagation
Two-level compact-grid parent interpolation in the shared GPU shader, plus upstream-style Welding camera Focus. See `Docs/Next00.674-NijiGpuGridPropagation.md` for supported scope, fallback, and verification.

## Next00.675 — Niji Multi-Seam Welding
Disjoint reciprocal multi-target seams and safe straight boundary refinement in the existing Niji Inspector. See `Docs/Next00.675-NijiMultiSeamWelding.md` for limits and validation.

## Next00.676 — Niji Advanced Physics / VMC
Directional, atomic multi-Part Auto-Physics and an opt-in nijiexpose-style loopback VMC Receiver feeding existing RatioBindings. See `Docs/Next00.676-NijiAdvancedPhysicsVmc.md` for scope and verification limits.

## Next00.677 — Niji VMC Options
Fixed 00.676 cumulative exact-base distribution and configurable loopback VMC receiver port/status. See `Docs/Next00.677-NijiVmcOptions.md`.

## Next00.678 — Niji Compound Tracking
Cumulative 00.676 base; nested RatioBinding compounds in the existing live controls and VMC source mapping. See `Docs/Next00.678-NijiCompoundTracking.md` for bounds and compatibility limitations.

## Next00.679 — Niji Expression / Event
Fixed 00.676 cumulative base; read-only bounded numeric expression and held-key/touch EventBinding in the existing live controls, including nested compounds and VMC source dependencies. See `Docs/Next00.679-NijiExpressionEvent.md` for limitations and tests.

## Next00.680 — Niji Tracking Editor
Fixed 00.676 cumulative base; parameter-axis Tracking cards with Ratio, Expression, Event and recursive Compound editing, persistent INP1 extension save via existing model editor, and session-only live Apply with VMC reconnection. See `Docs/Next00.680-NijiTrackingEditor.md`.

## Next00.681 — Niji DepthBone Refresh
Fixed 00.676 cumulative base. Arm-based Force Depth Bone Refresh of complete native scalar drivers to all linked cage deform keys, standard Neck Face::Roll parameter creation, complete baked driver admission in shared preview/live. See `Docs/Next00.681-NijiDepthBoneRefresh.md` for limits and verification.

## Next00.682 — Niji Advanced Depth Rigging
00.676 fixed cumulative base. Body::Roll and Face::Yaw-Pitch template baking, Add Standard Parameters menu and guarded pre-bake Fit Z to Depth. See `Docs/Next00.682-NijiAdvancedDepthRigging.md` for the authored-rest approximation and test limits.

## Next00.683 — Niji Automatic Rig Refresh
00.676 fixed cumulative base. Body::Yaw-Pitch standard template and guarded automatic baked-key refresh on DepthBone Inspector edits. See `Docs/Next00.683-NijiAutomaticRigRefresh.md` for restrictions and sparse interpolation approximation.

## Next00.684 — Niji Sparse Keypoint Interpolation
00.676 fixed cumulative base. Native five-point standard parameter axes and sparse scalar DepthBone driver resolution, preserving authored key flags and existing models. See `Docs/Next00.684-NijiSparseKeypointInterpolation.md` for limitations and upstream oracle fixture.

## Next00.685 — Niji Advanced Deformation
00.676 fixed cumulative base. Non-destructive sparse mesh/Grid/Path and scalar binding sampling, Cubic/Step interpolation and editing from sampled unset keys. See `Docs/Next00.685-NijiAdvancedDeformation.md` for validation and scope.

## Next00.686 — Niji Multi-Level GPU Deformation
00.676 fixed cumulative base. Three compact Grid levels via PMDA, static/Dynamic sampling and conservative CPU-reference admission. See `Docs/Next00.686-NijiMultiLevelGpuDeformation.md` for limits and validation.

## Next00.687 — Niji Dense Welding
00.676 fixed cumulative base. Dense-to-coarse weldedLinks with upstream-inspired scatter-add, and straight seam refinement preserving supported deformation keys. See `Docs/Next00.687-NijiDenseWelding.md` for scope and limitations.

## Next00.688 — Niji Nested Path GPU
00.676 fixed cumulative base. PMDB mode 7 reconstructs the effective child curve on GPU for supported two-level static Path chains, with PMD8/CPU fallback. See `Docs/Next00.688-NijiNestedPathGpu.md`.

## Next00.689 — Niji Dynamic Path Stage
00.676 fixed cumulative base. Driverless direct Dynamic Path post stage and existing Inspector toggle; existing SimplePhysics parameter-driver path may target it. Native connected drivers and mixed/nested Dynamic Path remain unsupported. See `Docs/Next00.689-NijiDynamicPathStage.md`.

## Next00.690 — Niji Connected Path Physics
00.676 fixed cumulative base. Direct Dynamic Path additive Pendulum / SpringPendulum, existing Inspector and session checkpoint integration. CPU solver; SDK/runtime unverified. See `Docs/Next00.690-NijiConnectedPathPhysics.md`.

## Next00.691 — Niji Path Physics Only
00.676 fixed cumulative base. Direct Dynamic Path imports with `physics_only` and a supported connected driver now use the physical residual rather than duplicating baked child deformations. Plain pose and reset preserve baked keys; existing Inspector protects driver removal. No new bake command or mixed Path support. See `Docs/Next00.691-NijiPathPhysicsOnly.md`.

## Next00.692 — Niji Path Deformation Baking
00.676 fixed cumulative base. Explicit static driverless direct Path bake, merges child keys, removes source deformation binding, sampled between-key deviation confirmation. See `Docs/Next00.692-NijiPathDeformationBaking.md`.

## Next00.693 — Niji Recursive Path Baking
00.676 fixed cumulative base. Static multi-Path subtree baking into terminal Parts, exact key-grid pose validation and existing Inspector confirmation. See `Docs/Next00.693-NijiRecursivePathBaking.md`.

## Next00.694 — Niji GPU Welding
00.676 fixed cumulative base. PMDC final GPU seam gather for supported one-to-one and dense-to-coarse links, bounded per-draw terms, CPU canonical pose and mask handling preserved. See `Docs/Next00.694-NijiGpuWelding.md`.

## Next00.695 — Niji Large GPU Deformation
00.676 fixed cumulative base. PMDD final large Grid (up to 17×17) and dense Welding (up to 160 terms), backward-compatible packet handling, CPU canonical pose and mask support. See `Docs/Next00.695-NijiLargeGpuDeformation.md`.

## Next00.696 — Niji Internal Tracking
00.676 fixed cumulative base. Optional Windows/Linux in-process nijiexpose C ABI adapter with face/gaze/head signal binding, explicit start/stop, local SDK staging and VMC exclusion. Native camera inference/build and other OS permissions remain unverified/unimplemented. See `Docs/Next00.696-NijiInternalTracking.md`.

## Next00.697 — Niji Tracking Runtime Integration
00.676 fixed cumulative base. Bundled pinned tracker source/model asset and shared environment setup, standalone upstream SDK build recipe, offline synthetic-image inference admission, checked publication and Start resume for Windows/Linux x64. Real SDK build and camera are not verified. See `Docs/Next00.697-NijiTrackingRuntimeIntegration.md`.

## Next00.698 — Niji Camera Controls
00.676 fixed cumulative base. Existing Tracking panel now connects upstream synchronous nt_devices name/index enumeration and explicit refresh/selection; optional session-local neutral head offset preserves face/gaze bindings. Camera preview and actual native inference remain unverified. See `Docs/Next00.698-NijiCameraControls.md`.

## Next00.699 — Niji Tracking Preview
00.676 fixed cumulative base. Bounded local RGBA camera preview with upstream face wireframe, separate preview-enabled SDK recipe and synthetic-image probe, existing Tracking panel and legacy SDK fallback. Actual camera/inference and Flutter remain unverified. See `Docs/Next00.699-NijiTrackingPreview.md`.

## Next00.700 — Niji Tracking Display Controls
00.676 fixed cumulative base. Independent V/W/T/B preview controls and scoped shortcuts; selected native RGBA layers, revision-safe display updates, raw diagnostic text and blendshape bars, separate schema-4 preview SDK recipe. Full SDK build and Flutter/device runtime remain unverified; macOS/mobile still unsupported. See `Docs/Next00.700-NijiTrackingDisplayControls.md`.

## Next00.701 — Niji Tracker Prerequisites & Lifecycle
00.676 fixed cumulative base. Approved Debian/Ubuntu tracker prerequisite installation (fixed apt plan and post-check), common camera lifecycle stop/guard and no auto-resume. No new OS backend or INP2 decoder; real package installation, complete SDK and Flutter/device runtime remain unverified. See `Docs/Next00.701-NijiTrackerPrerequisitesLifecycle.md`.

## Next00.702 — Niji macOS Tracking
00.676 fixed cumulative base. Reuse pinned upstream Apple Silicon SDK recipe with a standalone host adaptation, portable dylib relocation and validation, macOS camera entitlement and explicit AVFoundation permission gate. Actual macOS build/load/camera and Flutter remain unverified. Intel Mac/mobile not enabled. See `Docs/Next00.702-NijiMacOSTracking.md`.

## Next00.703 — Niji Android Tracking
00.676 fixed cumulative base. Android ARM64 Camera2 + pinned MediaPipe Tasks Vision with fixed bundled model, upstream landmark pose/gaze formulas, shared Tracking bindings and preview, explicit permission/stop and APK admission checks. Kotlin pose math tested against actual upstream C++; full Android/Flutter build and device inference unverified. iOS, Android x64 and Android Wire controls remain pending. See `Docs/Next00.703-NijiAndroidTracking.md`.

## Next00.704 — Niji Mobile Preview Controls
00.676 fixed cumulative base. Android wireframe uses the exact upstream face connectivity and independent Video/Wire modes with revision-checked shared UI transport. Actual Kotlin/C++ pixel parity tested; Flutter/Android full build and live camera remain unverified. iOS backend remains pending. See `Docs/Next00.704-NijiMobilePreviewControls.md`.

### Next 00.705 — Niji iOS Runtime Integration
Optional build-time iOS ARM64 MediaPipe plugin, shared Tracking channel and camera/preview adapter. See Docs/Next00.705-NijiIOSRuntimeIntegration.md; default IPA remains unchanged pending real Apple validation.

### Next 00.706 — Niji Mobile Acceleration
00.676 fixed cumulative base. GPU-first mobile MediaPipe delegates with one CPU fallback on recoverable failure; existing shared Tracking panel reports the delegate. Compiled Kotlin/Swift ownership tests use mock engines. Actual mobile GPU inference, Apple/Android builds, and Flutter execution remain unverified; iOS stays opt-in. See `Docs/Next00.706-NijiMobileAcceleration.md`.

### Next 00.707 — Niji Mobile Camera Rotation
00.676 fixed cumulative base. Mobile orientation revisions invalidate old camera frames and neutral head offset; Android updates its existing rotation convention during capture, iOS rotates/mirrors its portrait pixel buffer before both inference and preview. Compiled Kotlin/Swift tests pass; full SDK builds and live cameras remain unverified. iOS stays opt-in. See `Docs/Next00.707-NijiMobileCameraRotation.md`.

## Next00.708 — Niji Mixed Deformation

Driverless two-level static/dynamic Path filtering (pre then post) on leaf Parts, existing inspector/key/live integration. See `Docs/Next00.708-NijiMixedDeformation.md` for scope and verification limits.

## Next00.709 — Niji GPU Evaluation Optimization

Exact per-Part GPU admission reuse across different poses, bounded render-owned cache, ordered per-vertex Welding admission indexing. See `Docs/Next00.709-NijiGpuEvaluationOptimization.md`; canonical CPU pose and native ABI remain unchanged, actual GPU speed unmeasured.

## Next00.710 — Niji GPU Pipeline Optimization

Bounded immutable per-Part packet fragment reuse, preserving ordered draw/mask headers and all validation. See `Docs/Next00.710-NijiGpuPipelineOptimization.md`; existing PMB2/PMD ABI unchanged, real GPU performance unmeasured.

## Next00.711 — Niji GPU Extended Pipeline

Bounded PMD extension fragment reuse and direct synchronous native packet writing; existing PMD4–PMDD ABI and validation preserved. See `Docs/Next00.711-NijiGpuExtendedPipeline.md`; Flutter execution and real GPU performance unverified.

## Next00.712 — Niji GPU Native Optimization

Exact-content immutable native posed-vertex and deformation-uniform buffer caching; linear PMDC precision validation. Fixed cumulative 00.676 base. See `Docs/Next00.712-NijiGpuNativeOptimization.md`; Rust/Flutter compilation and actual GPU performance remain unverified.

## Next00.713 — Niji GPU Resource Reuse

Bounded internal render attachment and source/mask/blend BindGroup reuse with exact resource identity and unchanged queue/render order. Unique output buffers preserved. Fixed cumulative 00.676 base. See `Docs/Next00.713-NijiGpuResourceReuse.md`; real Rust/GPU execution unverified.

## Next00.714 — Niji GPU Topology Optimization

Immutable shared index and UV streams for dynamic topology leases; borrowed GPU UV cache lookups without per-draw UV vector regeneration. Fixed cumulative 00.676 base. See `Docs/Next00.714-NijiGpuTopologyOptimization.md`; Rust compilation and actual GPU execution remain unverified.

## Next00.715 — Niji Dynamic Pose Pipeline

Static topology stores only UV/index streams and draw metadata; PMD3–PMDD build final vertex arrays directly rather than cloning a five-component template and overwriting dynamic words. Fixed cumulative 00.676 base. See `Docs/Next00.715-NijiDynamicPosePipeline.md`; native compile and GPU execution unverified.

## Next00.716 — Niji Pose Stream Optimization

Reuse transient posed words, fixed-size uniform words, and borrowed exact GPU buffer cache lookups; only admitted misses retain immutable boxed keys. Fixed cumulative 00.676 base. See `Docs/Next00.716-NijiPoseStreamOptimization.md`; native compile and GPU execution unverified.

## Next00.717 — Niji GPU Admission Optimization

Reuse immutable geometry admission checks through the existing fragment cache and per-frame identity set; reduce framing and static Grid comparison allocations. All frame-wide and native checks remain. Fixed cumulative 00.676 base. See `Docs/Next00.717-NijiGpuAdmissionOptimization.md`; Flutter compilation and GPU runtime unverified.

### Next00.718 — Niji Deformation Integration

Mixed two-level static/dynamic Path trees now admit one Connected Pendulum or SpringPendulum driver, integrated into the existing Auto-Physics inspector and shared session/checkpoint pose evaluation. See `Docs/Next00.718-NijiDeformationIntegration.md` for scope and validation limits.

### Next00.719 — Niji Advanced Physics Integration

Multiple independent Connected Physics drivers on sibling Dynamic Path branches in a bounded two-level mixed tree, with model-wide 32 Path-driver admission and no partial registration on overflow. See `Docs/Next00.719-NijiAdvancedPhysicsIntegration.md` for scope and validation limits.

### Next00.720 — Niji Multi-stage Path Deformation

Recursive mixed static/dynamic Path trees with up to seven Path levels, independent connected drivers and existing outer-Path authoring. Pre then post, parent before child in each stage; final active filter retains existing GPU curve metadata. See `Docs/Next00.720-NijiMultiStagePathDeformation.md` for limits and verification status.

- Next00.721: bounded multi-stage Path Physics Only runtime and authored-pose bake; original driver inputs retained, nonlinear physical replay may differ. See `Docs/Next00.721-NijiPhysicsOnlyIntegration.md`.

- Next00.722: static Path GPU extension for the last three curve stages, preserving two-stage fallback and canonical CPU validation. See `Docs/Next00.722-NijiMultiStageGpuDeformation.md`.

- Next00.723: mixed Path rigid-chain and rigid-suffix GPU candidate fusion using existing PMD4/PMD8 with canonical CPU verification and terminal-curve fallback. See `Docs/Next00.723-NijiGpuMixedPathIntegration.md`.

- Next00.724: two independent nonlinear mixed Path GPU stages, shared posed controls, inner mixed key dragging, native iOS tracker default inclusion. See `Docs/Next00.724-NijiNonlinearDeformationPipeline.md`.

- Next00.725: mixed nonlinear pair with intervening/trailing rigid maps, extended compact GPU vertex coverage, shared curve evaluators, upstream Inspector curve selector placement. See `Docs/Next00.725-NijiMixedPathExtendedPipeline.md`.

### Next00.726 — Niji GPU Deformation Expansion
Triple mixed Path GPU candidate (PMDD mode 12, up to 76 compact vertices), rest cache allocation improvement, SpringPendulum arithmetic-order alignment, viewport-scoped model export shortcuts. See `Docs/Next00.726-NijiGpuDeformationExpansion.md` for limits and verification.

### Next00.727 — Niji Large Mesh GPU Pipeline
Mixed nonlinear Path batching for Normal unmasked Parts (existing 2,000-vertex tree scope), shared normalization and atomic multi-draw admission, shared bounded batch memo. See `Docs/Next00.727-NijiLargeMeshGpuPipeline.md` for topology, fallback and validation limits.

### Next00.728 — Niji Advanced Deformation & Editing
Path Define/Transform, viewport-scoped Tab, locked-center side rotation and along-curve movement with touch controls; guarded rest edits and atomic key updates. See `Docs/Next00.728-NijiAdvancedDeformationEditing.md` for restrictions and verification.

- Next 00.729: [Advanced Editing & GPU Integration](Docs/Next00.729-NijiAdvancedEditingGpuIntegration.md).

- Next 00.730: [Niji Physics Frame Recovery](Docs/Next00.730-NijiPhysicsFrameRecovery.md).

- Next 00.731: [Niji Node Panel Interaction](Docs/Next00.731-NijiNodePanelInteraction.md). Fixed cumulative update baseline: 00.730.

## 00.732 — Niji Node Selection and Weld Admission
- 00.730固定基準の累積差分。NodesのCtrl/Meta個別選択・Shift表示範囲選択・タッチ複数選択、右クリック/ツールバーメニュー、Inspectorの共通属性一括編集を追加。
- WeldingのGPU候補に描画インデックス未参照頂点を登録しない。CPU正規姿勢は従来どおり全頂点を処理。GPU上限160は維持。
- Flutter/Rust/GPU実行未検証。詳細は Docs/Next00.732-NijiNodeSelectionAndWeldAdmission.md。


## Next00.733 — INP2 and Variable-length GPU Welding

- 00.730固定基準の累積更新。INP2 `TRNSRTS2` DataNode reader/writerを追加し、INP_SECT/TEX_SECT/EXT_SECT、typed blob、CRC-32、vendor extensionを保持。編集後もINP2形式で保存。PNG/TGA/BC7 texture bytesを保持するがBC7 preview decodeは未実装。
- 密なWelding向けPMDE mode 13を追加。161〜6,000項の可変長read-only storage buffer、昇順compact-index gather、vertex shader binary search、8 MiB frame budget。従来PMDC/PMDDの160項以下経路は維持。
- CPU canonical poseは維持し、全Path/Grid/DepthBoneの可変長GPU化・完全GPU姿勢演算・GPU physics solver・mobile NPU・Apple cross-buildは未完成。
- `Docs/Next00.733-Inp2AndDynamicGpuWelding.md` 参照。Python reference checks passed。Flutter/Rust/WGSL実コンパイル、実機GPU、INP2実ファイルでの検証はSDK/fixture不足のため未実行。

## Next00.734 — DepthBone GPU Resource Reuse & Niji Batch Transform
- DepthBone authoring compute keeps one GPU pipeline per renderer session and reuses capacity-grown points/source/output/readback buffers. Device storage/buffer limits are checked before allocation. CPU canonical solver and tolerance fallback remain authoritative; no runtime skinning or GPU performance claim.
- Niji Nodes Inspector now applies X/Y translation, Z rotation and X/Y scale independently to multiple selected nodes. Unedited axes, Z channels and opaque transform metadata remain unchanged. Selection is rebased by stable UUID across same-model saves and reset on model switch; locked ancestors reject the batch transaction.
- Platform-specific Niji/DAW/file-picker/path capabilities were moved behind the five target adapters; common GUI `Platform.is*` checks were removed and adapter staging tests pass. OS-specific capture implementations remain adapter modules.
- `Tests/niji734_reference.py` adds 5,000 buffer-capacity, 1,500 randomized batch-transform and 1,000 stable-UUID selection-rebase cases. Flutter tests were added but not run without the SDK. Full package checks timed out and are not a release-wide pass.


## Next00.735 — Niji DepthBone Integrated Depth Edit

- 00.730固定基準の累積更新。GridDeformer / PathDeformerのDepth Editビューへ、リンクされたDepthRigRoot / DepthBoneの3D Rest骨格を同じyaw/pitch投影で重ねて表示。選択ボーンの強調、endpoint hit test、Bone XY / Bone Zの拘束ドラッグを追加。
- Bone XYは投影行列を逆変換し、target-local XY deltaをrig-localへ変換。Bone Zはカメラ深度軸へ射影。軸がedge-onの場合は編集を拒否し、誤ったZ移動を防止。
- 3軸Rest端点変更を既存DepthBone auto-refresh経路へ接続。対応済み・完全なGrid/Path変形キーだけを再生成し、既存のunsupported/sparse-key guardを維持。これは編集時の3D Rest骨格オーバーレイであり、runtime GPU skinningやGPU physics solverの完成を意味しない。
- INP1/INP2の既知 `com.inochi2d.inochi-session.bindings` tracking extensionは編集後も保持。未知のvendor extensionや手続き的depth-owned fieldは安全のため編集を拒否。
- `Flutter/test/niji735_test.dart` と `Tests/niji735_reference.py` を追加。10,000件のorthographic XY inverse、10,000件のtarget-to-rig affine vector参照試験が成功。INP1/INP2のtracking extension保持、未知extension拒否、edge-on軸拒否のDartテストを追加。Flutter SDKがないためDartテストは未実行。
- `Tests/niji729_reference.py`〜`niji735_reference.py`、`Tests/package_checks.py`の個別関連チェックを実行。総合package_checksは120秒でタイムアウトし、全体PASSとは判定しない。`niji728_reference.py`の上流fixtureは `/mnt/data/nijigenerate-main.zip` 不在のため実行不可。Flutter/Rust実コンパイル、WGSL、実機GPUは未検証。
- 詳細: `Docs/Next00.735-NijiDepthBoneIntegratedDepthEdit.md`。

## Next00.736 — Niji Runtime DepthBone Evaluation
- 00.730固定基準の累積更新。対応するDepthRigRoot/DepthBoneについて、再生中の実パラメータ値からFK・空間Top-K skinningを連続評価し、GridDeformer/PathDeformerの既存pose pipelineへ接続。生成済みdeform-key gridが全格子点でcanonical CPU skin結果と一致する場合だけlive評価へ切替。
- 手動編集済み・疎・共有・未知extension・非平面・未対応Source Rotation等のモデルは既存baked-key経路を維持。Rig単位で全対象を一括検証し、一部ターゲットだけを部分適用しない。
- DepthBone influence solverは現状CPU/double precision。後段のGrid/Path affine・vertex deformationとmesh rasterは既存GPU経路を利用するが、DepthBone自体のno-readback GPU solverやGPU physics solverを完成したものではない。
- `Flutter/test/niji736_test.dart`、`Tests/niji736_reference.py`を追加。Flutter SDKがないためDartテスト・実コンパイル・実機GPUは未検証。詳細は `Docs/Next00.736-NijiRuntimeDepthBoneEvaluation.md`。


## Next 00.738 — PathDeformer DepthBone GPU Skinning

- PMDF mode 15 applies DepthBone skinning to eligible direct PathDeformer control polygons in the same GPU command stream.
- Path control-point offsets are consumed before Bezier/Spline curve evaluation; no output readback is required.
- Eligible packet playback skips the duplicate CPU per-control-point influence solve. Rejected packets trigger a complete canonical CPU pose evaluation.
- `PuppetPose606.evaluate` remains CPU-only by default; only the native frame renderer opts into GPU packet-only playback. Physics dependency layers remain CPU-evaluated, with GPU packets generated only for the final render pose.
- Runtime GPU verification remains false until Flutter/Rust/WGSL builds and device tests are run.


## Next 00.739 — Connected Physics GPU & INP2 BC7 Preview

- Adds batched wgpu RK4 evaluation for independent SimplePhysics drivers in each dependency layer, with canonical CPU anchor evaluation and CPU fallback. GPU state is read back once per layer to feed downstream dependencies; this is not a no-readback physics solver.
- Adds BC7 DX10-DDS preview using a pinned pure-Rust decoder. Supports BC7 UNORM/SRGB 2D single-layer DDS payloads within bounded dimensions and memory. INP2 raw BC7 blobs without self-describing dimensions remain preserved but are not guessed or displayed.
- Runtime compilation, WGSL validation, real GPU execution and real-model BC7 validation are not claimed.
- See `Docs/Next00.739-ConnectedPhysicsGpuBc7Preview.md`.


## Next 00.740 — PathDeformer GPU Physics Batch

- Adds a bounded wgpu compute batch for independent PathDeformer Pendulum and SpringPendulum drivers (up to 32 paths, 2–8 control points each).
- Preserves the authored sequential point update order within each path and returns checkpointable integrator state with the deformed offsets.
- Renderer timeline opts in through the existing GPU-physics flag. Editor/model-test, nested/mixed Path scopes, invalid packets, missing GPU support, and native failures retain the CPU solver fallback.
- The batch currently performs one readback per batch for session-owned checkpoint state; it is not a no-readback physics pipeline. f32 GPU parity against the Dart double reference, runtime compilation, WGSL validation, real-device execution, long-run stability and performance remain unverified.
- See `Docs/Next00.740-PathPhysicsGpuBatch.md`.


## Next00.741 — Persistent Path Physics GPU State

The 00.741 playback path keeps eligible direct PathDeformer integrator state in a renderer-owned GPU storage buffer across frames. The 741 FFI ABI returns only 16 deformation-offset floats per driver (64 bytes), compared with the 00.740 64-float state packet (256 bytes). A tokenized 32-slot cache is invalidated on reset, restore, CPU fallback or CPU/GPU parity mismatch. The double-precision CPU solver remains canonical for checkpoints and rollback; editor and model-test evaluation remain CPU-first. See `Docs/Next00.741-PersistentPathPhysicsGpuState.md`.


## 00.742 — Persistent Connected Physics GPU State
- Adds a tokenized 32-slot same-device GPU state cache for eligible SimplePhysics drivers. The existing 00.639 ABI and solver remain available; the new additive 00.742 ABI accepts the same 16-float state/parameter row and uses two u16 flag words for a nonzero 32-bit motion token.
- GPU state0/state1 (anchor, bob, angular/linear velocity) is initialized only for a fresh token and retained in the storage buffer between frames. Per-frame writes update only parameters and driver flags. A safe LRU slot map never evicts tokens active in the current dependency-layer batch.
- The new compute path returns only four floats per driver (dx, dy, bobX, bobY), rather than the previous 12-float state/result packet: 16 bytes instead of 48 bytes per driver. The CPU double-precision motion remains canonical for checkpoints, rollback and parity checks; CPU and GPU are advanced in parallel and GPU output is used only while all four values remain within tolerance.
- Reset, checkpoint restore, hidden/unavailable anchors, native failure, invalid output, or parity mismatch rotate the token so stale GPU state cannot be reused. Editor/NijiLive model-test sessions remain CPU-only by default; the renderer timeline must explicitly opt into GPU physics.
- GPU RK4 uses the existing pendulum and spring-pendulum equations and preserves topological dependency-layer ordering. Readback is still required for the four render values; this is not a zero-readback solver and CPU integration is not removed.
- Added Rust slot/validation tests, Flutter ABI/parity tests, Python reference checks and an additive Apple C ABI declaration. Native Rust/Flutter compilation, WGSL validation and hardware GPU parity/performance remain unverified in SDK-free development environments.


## 00.743 — Shared Physics State & Niji Mesh Transforms

- PathDeformer and Connected Physics now use one shared token/LRU lifecycle manager with isolated 32-slot state banks per solver domain. Failed dispatches invalidate affected tokens before the next attempt; existing public ABIs remain compatible.
- The Niji mesh editor adds selected-vertex Rotate and uniform Scale tools around the selected-vertex centroid. Per-vertex deltas commit through the existing base-mesh or armed deformation-key edit path while retaining topology and document metadata.
- SDK-free reference tests cover shared state domains, token/LRU behavior, transform geometry and the 5OS adapter staging contract.
- `Tests/package_checks.py` reached its 300-second limit after many checks passed, so the full suite is incomplete. Flutter/Dart/Rust builds, WGSL validation and physical GPU execution remain unverified in this SDK-free environment. See `Docs/Next00.743-SharedPhysicsStateAndNijiMeshTransforms.md`.


## 00.745 — Shared GPU Deformation Stream & Niji Mesh Duplicate
- Direct Grid/Path DepthBone outputs now share one reusable same-device Storage Buffer with disjoint per-geometry ranges. The base offset travels through the unused `Affine659.grid_v.y` slot; the vertex shader reads `base + pointIndex`. Existing physics solver readback and fallback contracts remain unchanged.
- The Niji mesh editor can duplicate selected vertices and fully selected triangles, preserving UVs and recognized per-vertex attributes. Partial faces are not synthesized. Unknown vertex-indexed metadata, vendor extensions, deformation-key bindings, invalid indices and capacity overflow are rejected.
- Duplicate commits through the existing project save/undo path and only selects the copies after save succeeds.
- Python reference tests pass. Rust/Flutter/Dart compilation, WGSL validation, real GPU rendering, device testing and full package checks are not verified in this environment.


## 00.746 — Niji Mesh Merge & Topology Safety
- The Niji mesh editor can merge two or more selected vertices at their centroid. The lowest source index is retained, triangles that collapse to zero area by repeated indices are removed, and all recognized per-vertex arrays are compacted in lockstep.
- UV seams and differing normals/colors/tangents/weights/bone attributes are rejected; unknown vertex-indexed metadata, vendor extensions, deformation bindings and rigged/welded parts remain protected.
- The merged vertex becomes selected only after the existing project save path succeeds. Python reference checks pass; Flutter/Dart tests and actual GUI model editing remain unverified without the SDK/runtime.


## 00.747 — Niji Edge Subdivision
- Nijiメッシュ編集に2頂点選択による辺分割を追加。既存三角形の向きを保ち、中点へUVと既知頂点属性を補間。Bone Index不一致・非多様体辺・未知の頂点属性・変形キー付きPart等は安全のため拒否。
- 既存の保存/Undo経路へ接続し、保存成功後に新規頂点を選択。Niji参照試験を追加。
- Flutter/Dart実行・実機GUI・Rust/WGSL/GPUは未検証。
