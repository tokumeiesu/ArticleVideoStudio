# AVS Next 移行引き継ぎ仕様 — Foundation 05.36

## 基底

- Revision: Foundation05.36-FinalContract
- versionCode: 10279
- Source SHA-256: `5d22a2981bf13c9b022e66ac55a34fe331ff3fd2210563759d1fecee500657c6`
- Manifest SHA-256: `e179a06bfbb3a85f1ff3400f2efd543b2246099ded717d81248b29ee04b87a34`
- 05.35→05.36 delta SHA-256: `ed292391c086cd7a9c8d8f9b58dcc6d24f342c073be1ba7e7a72d799f91efc05`
- 944 manifest entries; GUI 678, Windows 10, Linux 10, Android 43, macOS 8, iOS 14 compile entries.
- C# compilation / NativeAOT / actual playback / GUI verification: NOT RUN. 正規フォント本体は引き継ぎZIPに含まれていないため現地の正規資産を使用する。

## 変更してはいけない編集契約

1. ワークスペースはドック配置のプリセット。ワークスペース名によって素材の編集可否・再生可否を分岐しない。ドック固有の設定はドックに所属する。
2. タイムライン上のフォルダー素材は正規の合成・階層データ。ドックはそのフォルダーIDを指定し、内部配置を表示・編集する。空フォルダー・入れ子・時間範囲・順序・削除・共通Undo/Redoを保存する。
3. 画像キャンバスと3Dモデリングは指定フォルダーのみを表示する。通常プレイビューは全タイムラインの現在の合成を表示し、直接編集はブラシ位置で可視最前面の素材へ反映する。専用透明クリップを暗黙に作成しない。未対応素材を透過扱いして背後へ誤描画しない。
4. Asset IDとPlacement ID、Folder IDを区別する。同一素材の複数配置を考慮し、編集範囲の方針が明確でない場合は既存素材を破壊せず配置の参照先を更新する。素材プールはライブ参照と再利用用スナップショットを区別する。
5. 一レーンにミキサー一個。空レーンも対象。削除時にチャンネルが消え、名前はレーン名。現在のC#版はIndexによるレーン参照を持つため、Rust移行時は旧Indexとの対応を保持し、安定したLane IDを導入する。
6. 保存・キャッシュはOpusを採用。リアルタイム処理は48kHz Float32 PCMを基本とし、圧縮処理は音声出力のクリティカルパスから分離する。ミックス途中での強制クリッピングを避ける。再生停止時の音源解放・適切なピーク保護を維持する。
7. 全5OSは単一の正規GUI・Coreを利用する。GPU表示、音声、カメラ、入力、配信、権限、OSファイル選択等の違いはアダプター内に隔離する。OS制約による非対応は明示する。
8. 外部ドックは登録ID・インスタンスID・APIバージョン・形式・権限を持つ。転送は共通コマンドを通る。JSON定義は実行コードではない。将来の実行機構は分離・権限検査を前提とする。

## 正規ソースと互換性の入口

| 対象 | Foundationソース | 移行時の注意 |
|---|---|---|
| 保存 | `Common/Program.cs`, `Common/WorkspaceWindow.Foundation334.cs` | `project.json`, `shared-assets.json`, `media-placements.json`, `tracks.json`, `vector-timeline-autosave.json`, `pending-save-v12458.json` の読み取り互換と復旧を優先。 |
| フォルダー | `Common/StudioHierarchyFix58.cs`, `Common/StudioFolderTimelineFix59.cs`, `Common/WorkspaceWindow.FolderTimelineFix59.cs` | `editor_folders_fix58`、`Id`, `Name`, `ParentId`, `Start`, `Duration`, `Members[{Kind,Id}]`, `TimeLocked348`, `Lane350`, `LocalPose`, `Attachments` を維持。親の時間範囲との交差・循環禁止。 |
| 画像 | `Common/StudioRaster349.cs`, `Common/WorkspaceWindow.Creative348.cs`, `Common/WorkspaceWindow.Raster349.cs` | 現行の上限1024px・12レイヤーは移行の永久仕様にしない。混在表示と編集を区別。 |
| 直接ペイント | `Common/WorkspaceWindow.HandwritingFix51.cs`, `Common/WorkspaceWindow.MediaEffectsR11.cs` | `VideoPaint534` の `FromSeconds536` / `ToSeconds536` は元素材秒で半開区間。両方欠落なら旧全時間。`MeshPaintBase536` は復元元素材のID。 |
| 3D | `Common/WorkspaceWindow.ModelingFix54.cs`, `Common/StudioModelingScene448.cs`, `Common/StudioModelingSceneGlb453.cs` | GLB + `.avsmesh.json` の編集用情報を保持。カメラ・ライトのフォルダー統合未完成。 |
| ドック | `Common/DockTransferRules.cs`, `Common/ProductionDockCatalog.cs`, `Common/Program.cs` | `workspaces-v1.json` と `external-docks-v1.json` は別。後者は `version:1`, `instances[{id,manifest,destination}]`。manifestは検証済みJSON文字列、destinationはドックID。素材選択は保存しない。 |
| 音声 | `Common/StudioCompressedPcm379.cs`, `Common/StudioInternalOpus424.cs`, `Common/WorkspaceWindow.Music354.cs`, `Common/Program.cs` | レーン・音源・ミキサー・出力機器の責任を分ける。高品質と低遅延の実測が必要。 |
| 回帰 | `Common/StudioPreflight422.cs` | C#テストをRustのfixtureへ段階移植。旧版のテストを実行せずPASS扱いしない。 |

## 未完成の移行対象（完成判定を保留）

- 3D：カメラ・ライト・親子変形を含むシーン全体の統合レンダリング、複数コレクション所属、外部GLB再編集。
- 画像：異なる寸法・動画・3D混在のフォルダー表示、時刻・入れ子・順序・変形・双方向編集の完全対応。
- 直接描画：全素材の統合深度・透明度・重なり判定、動画の実PTS・動体追跡、複雑なベクター、複数材質・未テクスチャ・外部GLB・ドラッグ中UV材質更新。
- 素材プール：階層編集、全属性を保持した再配置、バックアップでの参照ファイル保全（メッシュペイント復元元を含む）。
- ドック：個別インスタンスの独立ドッキング、すべての組み込みドックの統一登録、外部処理実行・配布・更新・権限UI。
- 音声：全音源・OpenUtauの音質実測、True Peak、低遅延・非ブロッキング音声スレッド、WASAPI/ASIOなどのアダプター。05.31で通常発音のユーザー報告あり。05.33以降の音質・05.36実機は未確認。
- ワークスペース固有機能分岐の全数監査、全OSの実コンパイル・実機回帰。

## 次回 AVS Next 00.01

Foundationを上書きせず別系列の完全ソースを構築。Flutter Material 3シェル、Rust Cargo workspace、FFI、1つのプロジェクト状態、フォルダーと素材の選択・追加・削除・Undoの最小縦断実装、旧形式の読み取り専用インポート、共通ドック登録を最初の目標とする。SDK導入と5OSビルドの入口を既存Universal Managerと整合させる。GPUテクスチャ共有と音声出力は早期の技術検証項目。Appleビルドは対応Mac/Xcode環境で確認する。

正式切替の条件：既存機能の同等性、上記未完成項目の実装・実機確認、保存復元の比較、全5OSの起動、同じGUI/操作契約。Nextの開発開始は正式切替を意味しない。
