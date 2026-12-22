# Next 00.104 — SharedLaneLoop
- Foundation 05.39 の `StudioLoopClock.cs` と旧 `WorkspaceWindow.LoopLanesR141f2b.cs` を参照。専用レーン境界や専用ワークスペースは移植せず、通常 Lane の `loop_enabled` として統合。
- 初期値 false、旧 Next JSON 互換。Foundation 読み取り専用 import は旧属性を legacy に保つが、旧ループを自動実行しない。`set_lane_loop` はロック、read-only、revision を検査し Undo/Redo・保存復元に従う。
- 今回採用した反復単位は各素材配置の [start,start+duration)。source_in を保持。開始前は出力しない。ループ同士の重なりは通常の合成・ミックス順で扱う。フォルダー自体は反復せず、子素材の反復は祖先フォルダーの終了に制限する。分割・トリムは配置周期を変更する。
- ルート配置は有限の再生・書き出し要求範囲で反復。通常の再生停止位置は配置の最大終端のまま。無限ライブ再生ではない。明示した長い書き出し範囲は Core で反復可。既存の WAV/Opus/AVI/PNG 上限を維持。
- preview::plan と GPU 連番/AVI の映像、PCM ストリームと WAV/Opus/AVI の音声を接続。PCM は 48 kHz の有理数周期でサンプル丸め累積を防ぐ。クロスフェードは未実装。元データ長を超えた位置の扱いは既存デコーダのまま。
- 共通 Flutter のレーンヘッダーに Material 3 tonal icon toggle、ON/OFF ツールチップ、反復継続部分を非編集の色帯で表示。再生中の切替は既存の編集安全契約に従い停止して変更。音声ライブミックスだけの動的変更は維持。
- 既存対応形式のみ。キャプチャ、ライブ配信、汎用動画デコード、MIDI 合成、動的3D/2Dアニメーション、フォルダー全体の反復、独立した素材フォルダー保存は未完成。Material Design 3 Expressive と 8 ワークスペースは継続。
- SDK 実コンパイル、デバイス/GPU/GUI 確認は未実施。Python 独立参照試験と静的検査は実行、Rust 単体試験は追加のみ。
