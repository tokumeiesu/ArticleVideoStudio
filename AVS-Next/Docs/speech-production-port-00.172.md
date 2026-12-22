# 00.172 SpeechProductionPort — 第二段階第12回

旧版 Foundation05.39 の `SpeechService.cs` (speakers/audio_query/synthesis、上限、loopback)、`WorkspaceWindow.LocalTtsR117.cs` (1〜6話者、話者・モデル、会話編集、自分で作成)、`StudioSpeechProvidersR141ifix14a.cs` (provider+style identity)、`WorkspaceWindow.AiCenterR134.cs` (環境・ジョブ)、`ProductionJobs.cs` を参照。

- AIセンターと音声・会話の独立ドックを共通登録。接続設定・モデル一覧・台本はドック外の SpeechProduction が保持し、共通 ProductionJobs を使用する。新規ワークスペースや別プロジェクトは作らない。
- 起動済み VOICEVOX / AivisSpeech の互換HTTP APIのみ。標準候補は 50021 / 10101。数値loopbackのみ、リダイレクト・プロキシを拒否、応答容量制限、要求ごとの期限。話者一覧の取得を合成成功と表示しない。最大6人、100発話、12000文字。各発話の話者、順序、本文、速度、音量、間隔を編集。話者モデルを押して発話を追加。
- WAVを実際に取得し既存Rust Opusエンコードを隔離workerで実行。WAVは変換後削除。全発話の変換成功後のみ PublishSpeech を実行。Coreはファイルの実デコードから長さを求め、空き汎用レーンまたは新規レーンへ順次配置、フォルダー範囲とロックを検査、一括Undo/Redo。最大合計300秒の音声、間隔最大5秒。元の発話本文・provider・style IDは素材メタデータに保存。再配置時も音声長を使用。
- 中断要求でHTTP接続を閉じる。Opus変換中は変換が戻った後に中断を確認する（外部サーバーの計算中止は保証しない）。失敗/中断時は未登録の作業ディレクトリを削除。プロジェクトrevision・tick・フォルダーフォーカス変化は配置を拒否。成功済みの素材はUndoで参照解除しても履歴のためファイルを保持。
- Android releaseのネットワーク権限とloopback cleartext設定、macOS client entitlement、iOSローカル通信設定をアダプターに追加。実端末接続は未確認。

## 残存差異
- 起動済みのローカルエンジンのみ、内部エンジン（VOICEVOX native / AIVMX / OpenUtau / 重音テト話し声風）・ワンタップ導入・ランタイムモデル取得・AIセンターの他用途・記事から台本生成・自動ラベル・GPU選択・VRAM解放管理は未移植。合成やインストールを実行済みとは表示しない。
- 設定・未確定台本はアプリセッション内のみ。既存プロジェクトの台本データ変換、発話プレビュー、ピッチ/抑揚調整、歌唱転用、字幕生成は残る。外部エンジンはユーザーが起動し、終了もユーザー管理。GUIと実OS通信、Opus変換を含む全体試験はSDKがなく未実行。音声生成の実エンジン接続を検証済みとはしない。
