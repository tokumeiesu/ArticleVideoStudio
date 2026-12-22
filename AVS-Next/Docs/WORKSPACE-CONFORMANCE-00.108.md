# Next00.108 — OBS参考のファイル入力・配信ドック基盤
- 参考: https://obsproject.com/kb/Sources-Guide 、https://obsproject.com/kb/Media-Sources 、https://obsproject.com/kb/audio-mixer-guide/ 、https://www.bandicam.jp/hacks/obs-studio-review/ （＋メニューの画像）、https://m3.material.io/components/cards/overview 。OBSのソース追加・可視性・順序・音声を共通カードGUIに接続する段階。
- 8ワークスペースは変更せず、全ワークスペースの追加メニューに「ライブ配信」ドックを追加。独立したシーン/ソースデータは作らない。通常のAsset/Lane/Nodeに既存legacy属性でソース配置を識別する。１コマンドで通常レーン・素材・配置を追加、再生ヘッド位置、初期ループON。前面レーンに追加。AVI/WAV/Ogg Opusはデコーダーの長さ、PNGは5秒。時間はプロジェクトtickへ切り上げ（最大1 tickの末尾誤差）。
- 表示は映像のみ、音声ミュート・ループ・順序は所属レーン全体。音声ピークは既存PCM生成値。追加後の配置・素材情報、Undo/Redoは既存Coreを共有。配置削除後も素材および空レーンは保持する。ファイルは既存アプリデータにコピーし、登録失敗時にはコピーを削除する。
- 入力はAVS MJPEG/PCM AVI・WAV・Ogg Opus・PNGに限定。MP4等、カメラ、キャプチャ、ネットワーク入力、ライブエンコード、配信サービス接続、無限再生は未実装。デバイス操作ボタンを動作済みとして表示しない。外部プラグイン追加なし。全OS共通GUI/Core、Foundation・Manager・SDK・署名不変更。Material 3 Expressiveテーマを継承、完全準拠の認定はしない。
- Rust/Flutter実コンパイル、追加ネイティブ/ウィジェットテスト、全OS実機動作未検証。
