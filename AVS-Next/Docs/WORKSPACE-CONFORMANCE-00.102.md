# AVS Next 00.102 — 開発契約再照合（2026-12-10）

正規基準: `AVS-Next-Migration-Handoff-05.36.md` の8項目と `../DEVELOPMENT-RULES.md`（引き継ぎルート）、ユーザーの8ワークスペース指定。00.101は未実機検証であり、Foundationを廃止できる状態ではない。今回の更新は基盤の修正を優先し、予定していたGLBスキン読み込みは延期する。

## 参考資料と受入基準

- 素材・編集・書き出し: Microsoft Clipchamp公式 [編集](https://support.microsoft.com/ja-jp/clipchamp/how-to-edit-a-video-in-clipchamp)、[タイムライン](https://support.microsoft.com/ja-jp/clipchamp/how-to-work-with-the-timeline-in-clipchamp)。素材ライブラリ、プレビュー、タイムライン、書き出しが同一編集内容に基づく。AVSのフォルダー・混在素材・ドックの契約が優先。
- 画像編集: CLIP STUDIO PAINT公式 [画面構成](https://help.clip-studio.com/en-us/manual_en/060_pc/Interface.htm)、[レイヤー](https://help.clip-studio.com/en-us/manual_en/180_layers/Using_layers.htm)。左の描画ツール、キャンバス、右のレイヤー・ツールプロパティ、共通カラーサークル。階層・マスク・クリッピング・合成・筆圧・選択と編集対象の一致を検証する。
- 2Dモデリング: Live2D Cubism公式 [ビュー](https://docs.live2d.com/en/cubism-editor-manual/about-viewarea/)、[パーツ](https://docs.live2d.com/cubism-editor-manual/edit-parts/)、[手動メッシュ編集](https://docs.live2d.com/cubism-editor-manual/mesh-edit-manual/)、[パラメータ](https://docs.live2d.com/en/cubism-editor-manual/palametorpalatte/)。パーツ、デフォーマ、ArtMesh、パラメータ、物理演算、属性を共通ドックとして配置し、表示・選択・編集を同期する。
- 3Dモデリング: Blender公式 [ワークスペース](https://docs.blender.org/manual/ja/5.0/interface/window_system/workspaces.html)、[アウトライナー](https://docs.blender.org/manual/en/5.0/editors/outliner/usage.html)、[コレクション](https://docs.blender.org/manual/en/5.0/scene_layout/collections/collections.html)、[選択同期](https://docs.blender.org/manual/en/5.0/editors/outliner/selecting.html)、[モード](https://docs.blender.org/manual/en/5.0/editors/3dview/modes.html)、[標準キー](https://docs.blender.org/manual/ja/5.0/interface/keymap/blender_default.html)。中央ビューポート、左ツール、右アウトライナー・プロパティ、下タイムライン。Tab、G/R/S、F3、N/T、視点、モード別メニュー、ドラッグ・選択とUndoの受入試験を実行する。Blenderの複数コレクション所属とAVSの単一親フォルダーは同じではないため、安易な別階層を導入しない。
- アニメーション: ユーザーの個別参考元を今回の取得範囲で特定できなかったため、Blender [Dope Sheet](https://docs.blender.org/manual/en/5.0/editors/dope_sheet/introduction.html) と Cubism [Timeline](https://docs.live2d.com/en/cubism-editor-manual/timelinepalatte/) を暫定比較元とする。共通タイムラインの秒基準・キーフレーム・補間・再生ヘッドを共有する。独立時間軸を作らない。
- DAW: Studio One公式 [編集](https://support.presonus.com/hc/en-us/articles/28825440059149-Studio-One-Pro-7-More-Efficient-Editing)、後継Fender Studio Pro [Note Editor](https://fenderstudiopromanual.fender.com/en/Content/Editing_Topics/Note%20Editor.htm)。アレンジ・ピアノロール・ミキサー・トランスポート、レーンとチャンネルの同期、外部MIDI・録音・音源・歌唱・VST3/CLAP・バスを実際に検証する。
- 配信: OBS公式 [Sources Guide](https://obsproject.com/kb/sources-guide/)、[Overview](https://obsproject.com/kb/obs-studio-overview)。ソース追加と選択、共通変形、プレビュー・出力。AVSはOBS不要で既存の素材配置・任意レーンのループと同じ実体を使う。専用レーンや第9ワークスペースを要求しない。
- 外観: Google [Material 3 Cards](https://m3.material.io/components/cards/overview)（JSサイトの本文取得不可）、Flutter公式 [Material 3](https://docs.flutter.dev/release/breaking-changes/material-3-migration)、[Card](https://api.flutter.dev/flutter/material/Card-class.html)。M3の色・状態・カード・アクセシビリティをベースに、各参考ソフトの配置・操作・機能を再現する。単に `useMaterial3:true` で準拠完了としない。

## 00.101ソース監査と今回の変更

| 契約 | 00.101実装上の証拠 | 00.102 |
|---|---|---|
| 8ワークスペース、機能分岐なし | `main.dart` 7プリセット、AI・配信が独立、素材/書き出し/アニメーション欠落 | 8プリセットと単一ドックカタログ。旧配置の対応する5名称を移行、AI・配信の旧配置は元の保存ファイルに残す。新規3プリセットは初期配置 |
| Folder ID = 正規の実体 | `Core/avs_core/src/lib.rs` Node.parent, asset=None, validate, move/trim/group/ungroup/delete/reparent/undo | `folder_kind` image/scene/nullを追加。通常クリップと同じレーン、追加・型変更は検証付きコマンド。階層ドックとプールは同じ nodes を読む |
| プール階層・再利用 | 00.101 全フォルダーを平坦に列挙、ライブ参照のみ | 入れ子のフォルダーと子配置を展開/折りたたみ。スナップショット、フォルダー丸ごと再配置は未実装 |
| タイムライン内を開く/閉じる | 共通 boundFolder が通常プレビューも変更 | ダブルタップでフォルダーへ入り親ボタンで戻る。通常プレビューは全plan。専用画像・3Dフォルダー指定は別々 |
| 画像レイヤーとキャンバス | `folderImageLayers`, `replace_image_layer`、画像の描画・合成・不透明度 | 独立画像レイヤードックを共通階層ビューとして追加、画像キャンバスと同じFolder ID・選択。混在素材の完全合成・時刻/変形対応は未完成 |
| シーンコレクションと3D編集 | 単一AVSM編集ダイアログ、モデルごと独立レンダリング | 独立フォルダー階層と現在時刻のフォルダー内合成確認。選択配置のAVSMを編集して新Asset IDへ差し替え（他の配置と素材プールの元データ保持）。真の3Dシーン/カメラ/ライト/全オブジェクト選択は未完成 |
| 3D Blender操作 | mesh_editor.dart と各 mesh_*.dart の機能群、個別ダイアログ多数 | Blenderのモード/左ツール/右プロパティ/全ショートカット完全互換ではない。今回そこを完成とはしない |
| Material 3 | useMaterial3、ColorScheme、Card、自由分割 | Card.filledに統一した外枠。画面全体、密度、色、狭幅、タッチ、アクセシビリティは実機監査待ち |
| 全素材リアルタイム | preview.rs、raster_preview.dart、gpu.rs、PCM、限定AVI/AVSM/AVSV | 全タイムライン表示へ戻した。テキスト・puppet・汎用動画・MIDI音源・直接ペイント・GPU共有テクスチャは未完成。3D確認は2D合成であって3Dシーンではない |
| DAW | mixer、一レーン一チャンネル、PCM/Opus、pan/solo | 本格ピアノロール、録音、音源、OpenUtau、プラグイン、バス未移植 |
| ライブ配信とループ | Laneにループ設定なし。Next Coreにキャプチャ/配信入力経路なし | 未移植。Foundationの実装を参照し任意レーンのループ、キャプチャのループ扱いを次段で優先 |
| AIワンタップ・共同編集 | 外部ドックJSON relayはあるが、AI導入・実行・モデル管理・エージェント編集なし | 未移植。共通導入ウィザード、工程単位ロード解放、素材/配置/フォルダーIDを使う同じ検証・Undoコマンドへ統合する。AI専用ワークスペース不要 |
| 5OS | 共通Flutter/Core、Adapters | 同じソース。実コンパイル・動作未検証 |

## 完成判定

「参考元の動画を見ればAVSが操作できる」は機能一覧ではなく、操作順序・モード・ショートカット・実機の画面比較で合格させる。まず共通フォルダー／合成／編集コマンド、ループ・ライブ入力、AI、2D/DAW/アニメーションを優先し、既存の詳細メッシュ機能は維持する。実際の参考動画再生やAVS画面録画を比較できていないため、全体の準拠を証明していない。

## 検証

新規Dart単体テスト2件、Rust typed_folder_contract / mesh_placement_edit_does_not_change_other_instances を同梱。SDK不在で未実行。独立階層参照300構造／900スコープ比較・300配置分離比較、全69種類のPython参照スクリプト、83 Python構文、静的接続検査、5OS模擬アダプター6件、Manager 8件を実行。次段階で独立3Dシーンと全体合成の統合、フォルダーの完全スナップショット、直接描画とライブ入力を実際に検査する。
