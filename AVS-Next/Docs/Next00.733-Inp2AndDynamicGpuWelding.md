# Next00.733 — INP2 DataNodes and Variable-length GPU Welding

## 基準・配布

- 正規の累積更新基準: Next00.730 / versionCode 730
- 基準 `NEXT-MANIFEST.json` SHA-256: `d9e34a28451b5b4deba72222f8728909cbe4734d69035d3250942640d516f5b6`
- 今回のターゲット: Next00.733 / versionCode 733
- 配布は00.730からの累積exact-base delta。00.731・00.732を先に適用する必要はない。
- Flutter/Rust/WGSL実コンパイルと実機GPU・モデル読込はSDKのない作業環境では未実行。Python参照検査のみ実行。

## 1. INP2形式

`Flutter/lib/inp2_codec733.dart` にINP2 DataNodeの境界付きreader/writerを追加し、`PuppetDocument`に接続した。

- 署名 `TRNSRTS2` を検出してINP2として読み込む。INP1 `TRNSRTS\0` の既存パーサーと保存形式は維持。
- DataNodeのnil/bool/int32/uint32/float32/string/blob/array/object、object key、array/object end sentinelを処理。
- 24-bit長フィールドとlong-length sentinel、32-bit padding、blob CRC-32（INP2仕様例のnetwork byte order）を検証。仕様本文はlittle-endianと記載する一方、掲載byte例はbig-endian word表記のため、root tagでbyte orderを検出し、読み込んだ順序を編集・保存後も保持する。
- `INP_SECT`、`TEX_SECT`、`EXT_SECT`を分離。root内のblob、texture blob、vendor extension blobを保持。
- 編集・root変更・画像追加・Tracking extension更新後もINP2として保存し、INP1へ暗黙変換しない。
- texture format 0 PNG、1 TGA、2 BC7のバイト列を保持。BC7は現在のFlutterプレビューdecoderでは未対応のため、モデル全体を落とさず明示的な警告表示にする。
- 不正なタグ、重複キー、CRC不一致、途中終了、過大な階層・要素数・ファイルを拒否する。

安全上限: ファイル256 MiB、文字列32 MiB、blob128 MiB、DataNode 1,000,000個、深さ128、texture/vendor section各4,096件。未知タグは推測解釈せず拒否する。

保存は意味的な再シリアライズであり、入力ファイル全体のbyte-identical保証ではない。認識したDataNode型・順序・数値・blob値とvendor extensionの内容を保持する。

## 2. PMDE 可変長GPU変形データ

既存PMDC/PMDDを壊さず、密なWelding用に新しい`PMDE` affine packetを追加した。

- 160接合項以下は従来のPMDC/PMDD mode 8/10を使用。
- 161〜6,000項はmode 13を使い、geometryごとに`u32 count + vec4<f32>[]`を可変長で送る。
- PMDEは他の既存Path/Grid/Pair/Tripleモードと同じframe内で共存できるよう、既存のdraw-major extension planesを保持し、最後にgeometry順のdynamic term planeを追加する。
- Rust側でcount、有限値、weight、compact vertex index、昇順ソート、precision bound、geometry lease budgetを検証する。1フレームのdynamic termsは8 MiB以下。
- GPU側はbinding 7のread-only runtime storage arrayへ実際のterm数だけuploadする。termはcompact vertex index順に並べ、vertex shaderはbinary searchで一致範囲を探す。全頂点×全termの線形走査を避ける。
- Source BindGroup cacheのkeyにdynamic buffer identityを追加し、同一texture・affine bufferでも異なるweld bufferを誤共有しない。
- storage buffer非対応adapterでは旧PMDC/PMDD経路を維持する。161項以上のPMDEをそのadapterで描画するfallbackは未実装。

CPUのcanonical poseとadmission検証は維持。今回の変更は密なWeldingのGPU転送・shader適用を可変長化したものであり、全Path/Grid/DepthBoneのGPU変形データが無制限になったわけではない。

## 3. 追加検査

- Flutter tests: `inp2_codec733_test.dart`, `puppet_weld_gpu733_test.dart`
- Rust tests: PMDE frame decode、term count/index/order/bounds、trailing bytes、frame lease assignment
- Rust unit tests: dynamic weld slice exact word count、empty slice minimum binding size、fallback slice
- Python reference: `Tests/niji733_reference.py`。DataNode framing/CRC/vendor blob、PMDE draw-major plane/count/vec4 layout、source wiringを検査。
- package checksからPython referenceを呼び出す。

実行済み: `niji694_reference.py`, `niji695_reference.py`, `niji729_reference.py`, `niji733_reference.py`。Flutter/Rust SDKがないためDart analyzer/test、Cargo test、WGSL validation、実GPU実行は未実行。

## 4. 継続課題

- 全Path/Grid/DepthBone用の可変長GPUデータとStorage Buffer化
- CPU姿勢演算の完全GPU化（現在もCPU canonical poseを維持）
- Connected Physics / Physics OnlyのGPU solver化
- Mobile NPU delegateと実機推論
- Apple cross-buildのManager統合・署名・実機検証
- INP2 BC7テクスチャのGPU/Flutter preview decode
- NijiLive準拠GUIの複数ノード変形、Inspector、メッシュ/パラメータ編集の継続移植
