# 00.144 旧Avalonia仕様への回帰
参照: Foundation 05.39 handoff Source/Common/WorkspaceWindow.NavigationFix101.cs (ShowDockPickerFix101), StudioDockSearchFix101.cs, WorkspaceWindow.FolderTimelineFix59.cs (SelectFolderRowFix59, SaveTimelineFolder530, PlacePoolFolder530, live folder pool), WorkspaceWindow.HierarchyFix58.cs, WorkspaceWindow.Raster349.cs, WorkspaceWindow.ModelingFix54.cs.
- 全登録ドックの共通検索一覧から配置。表示済みをクリックしても消さない。削除は明示操作。ワークスペース名による機能分岐を撤廃。
- 階層管理は特定のフォルダーに限定。タイムライン選択、フォルダーメニュー、対象選択ダイアログから同じプロジェクト内のフォルダーを参照。
- タイムラインのフォルダーアイコン→素材プールでスナップショット登録。素材プールから通常レーンにドラッグして位置・レーンを指定。既存のCoreコマンドに任意のルートレーンを追加。子のレーン・相対時間は維持。
- 未完了: 旧版未移植ドックの全実装、すべての種類の任意複数配置、全素材の共通D&D、フォルダーのインライン展開、実機検証。登録済みドックだけが実際に表示可能。

## 旧版の実ソースで確認した構造と移植差分
- `Program.cs` の `_dockNamesV12115` と `WorkspaceWindow.NavigationFix101.cs` の `ShowDockPickerFix101`：カタログ全体を検索し、ワークスペースの Visible は表示状態にのみ利用。Next は全登録タイプから検索し、配置済みを再選択しても削除しない。
- `WorkspaceWindow.FolderTimelineFix59.cs`：`SelectFolderRowFix59` は共通のフォルダーIDを階層編集へ引き継ぐ。`LiveFolderData531`、`SaveTimelineFolder530`、`PlacePoolFolder530` は枝全体を再利用する。Next は既存の Rust `capture_folder_asset` / `duplicate_folder` / `place_folder_asset` を UI ドラッグ経路から利用し、ルートのドロップ先レーンを指定できるようにした。
- `WorkspaceWindow.Raster349.cs`、`WorkspaceWindow.ModelingFix54.cs`：タイムラインフォルダーをキャンバス・モデル編集へ接続する。Next の image/scene 参照も同じノードを利用。
- 普通素材も同じ通常レーンへのドロップを追加。フォルダーの子孫の相対時刻と内部レーンを変えない。レーン移動・タイムライン内移動のジェスチャは従来どおり。

## 未移植ドックの確認（旧版 Program.cs の一覧より）
旧版に存在する AI編集、AIセンター、音声・会話、資料画像検索、映像・音声解析、JIZURA 歌詞PV制作、トラッキング、2Dモデルキャンバス・2Dパーツ階層・2D属性・2Dパラメータ・2Dリグ・2D物理演算・2Dメッシュ・2Dモーション・2D素材管理、素材・姿勢編集、素材固有キーフレーム、素材の振る舞い（ノード）、ピアノロール・歌唱、楽器・音源ブラウザー、音楽トランスポート等は、同等の独立ドックとしての完全な移植が未確認または未完了。PBRマテリアル、UV・テクスチャ、スカルプト、骨格・リグ、画像ツール、サブツール、ツールプロパティ、カラーサークル等は既存編集機能に含まれる部分があるが、旧版と同等の独立ドック化は未完了。これらを表示だけの空ドックとして登録しない。

## 制限・未検証
- ワークスペースごとの種類許可は設けない。従来の番号付き複数配置は互換のため残る（プレビュー8、タイムライン2）。任意の同種インスタンス管理は今後の課題。
- 外部ドック定義・プロファイルサイズ・Coreの階層深さ等の入力安全性の上限は残す。
- 階層管理のフォーカスはプロジェクト固有の一時状態。再起動復元、ライブフォルダーの完全な閲覧動線、2D等の型付きフォルダーの編集連携、インライン展開は未完成。
- Flutter/Rust SDKがないため新規テストは未実行。実機GUI検証なし。
