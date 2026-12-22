# 00.154 旧Avalonia版の構造照合と不要UI整理

## 参照元・優先順位
- `AVS-ChatHandoff-0.1.0-foundation.5.39-mobilecompilerhotfix-20261210-065732-166a06e4.zip` の `Source/` を展開して参照。`HANDOFF.json` と `Source/Common/avs.project.json` の revision は Foundation05.39-MobileCompilerHotfix。Manager 同梱 `ManagerRelease/Update/` は旧版であり、今回の正規参照ではない。`Program.cs` 内の古い LiveBuildRevision 定数は製品マニフェストより優先しない。
- 00.153 の NEXT-MANIFEST と直前差分の target-manifest を照合してから 00.154 を生成。
- 最新の利用者明示仕様 > 正規旧版の実際の機能・操作 > Next 既存実装。旧版の移行用互換コードや未実装のプレースホルダーを新しい機能として復活させない。旧版の不具合まで再現することは目的ではない。
- 今回は全体の責任境界と主要機能の実装を横断調査した。全 C# ファイルの全分岐をレビューしたわけではない。旧版にも未完成・実機未検証部分はある。

## 確定した責任境界
| 領域 | 参照元（Source/Common 以下） | 移植時の契約 |
|---|---|---|
| 共通UI・OS | `avs.project.json`、`Program.cs`、Common/OsAdapters・Rendering と Source/Adapters | 共通のUI・操作・編集契約。OS固有入出力、権限、GPU、デバイス等はアダプターに閉じ込める。 |
| ドックと配置 | `Program.cs:WorkspaceStateV12130, ShowDockInWorkspaceV12130, _dockNamesV12115`、`WorkspaceWindow.NavigationFix101.cs`、`ProductionDockCatalog.cs` | 全登録ドック一覧は常時アクセス可能。ワークスペース名は機能許可を決めない。表示済みなら前面へ。標準プリセットは配置データのみ。 |
| 転送 | `DockTransferRules.cs:DockRegistry532, ExternalDock535, ExternalDockState536` | ドック入力・出力能力と権限を登録。素材IDと配置ID、範囲やノード文脈を混同しない。宣言JSONを任意コード実行にしない。 |
| 廃止UI | `WorkspaceWindow.UnifiedPoolFix48.cs:IsRetiredDockFix48, MigratePoolLayoutFix48`、`WorkspaceWindow.Creative348.cs:MigrateArticleLayout350, RemoveImageHandDock351` | 廃止済み素材ドック、旧素材プール、簡易タイムライン、旧記事・台本ドックは復活させない。互換IDの読み込みと表示用UIは別物。 |
| 素材と配置 | `Program.cs:SharedAssetV12132, MediaPlacementV12134`、`WorkspaceWindow.UnifiedTimelineFix49.cs` | 素材実体と時間上の配置を分離。単一タイムライン・素材プール・共通選択と編集履歴。素材種別はデコードや編集能力に使い、通常レーンの許可条件にしない（利用者の明示仕様）。 |
| レーン・フォルダー | `Program.cs:NormalRow350, folderTrack350, nested350, TrackTop350, FolderChildrenTop350, LaneAt350`、`WorkspaceWindow.FolderTimelineFix59.cs:FolderRowsFix59, DrawFolderRowsFix59`、`StudioHierarchyFix58.cs:Folder, Lane350, EffectiveRange` | フォルダーも通常レーン上のクリップ。同一レーン複数可。開閉は所属レーン内部に追加表示。子表示行を実レーンとして作成しない。全種素材を混在可。上段が前面。旧版の一部フォールバック（VectorRow350 の種別照合など）を利用者の明示した非種別レーン契約へ持ち込まない。 |
| 階層 | `WorkspaceWindow.HierarchyFix58.cs:Choose, EditHierarchyFix58`、`WorkspaceWindow.Creative348.cs:FocusFolder348`、`WorkspaceWindow.FolderTransformsFix60.cs` | 特定フォルダーにフォーカス。表示絞り込みで再生・出力を変えない。フォルダー全体の時間・姿勢・子孫・拘束を扱う。時間固定は編集ロックと区別。非破壊クリッピング、フォルダー資産の再利用。 |
| 画像 | `WorkspaceWindow.Raster349.cs:BuildRaster349, RefreshFolder532, CommitFolder532`、`WorkspaceWindow.Creative348.cs:ImageWorkspace348, LoadRasterFolder532, CommitRasterFolder532` | 実タイムラインフォルダーの子配置を直接編集。キャンバス・画像ツール・サブツール・ツールプロパティ・カラーサークル・レイヤー・ナビゲーター・コマンドは独立ドック。画像だけの別プロジェクトを作らない。 |
| 2Dモデル | `WorkspaceWindow.PuppetModeling351.cs`、`WorkspaceWindow.InochiDockR141h3a.cs`、`Program.cs` の2Dドック登録 | パーツ階層・属性・パラメータ・リグ・物理・メッシュ・モーション・素材管理・キャンバス。共通素材に紐づくモデルの実データを編集。 |
| 3Dモデル | `WorkspaceWindow.ModelingFix54.cs:ModelingSessionFix54, BuildRigDockFix68`、`StudioModelingScene448.cs` | 同一モデル状態（基底/評価済みメッシュ、モディファイア、マテリアル、骨格、スキン）を編集する独立ドック。PBR、UV、スカルプト、リグを一つのプリミティブダイアログに置き換えない。 |
| アニメーション | `WorkspaceWindow.TimelineKeysFix72.cs`、`WorkspaceWindow.KeyChannelsFix73.cs`、`WorkspaceWindow.KeyMoveFix74.cs`、`WorkspaceWindow.KeyCurvesFix75.cs`、`WorkspaceWindow.AssetActionsFix76.cs`、`WorkspaceWindow.AssetGraphFix78.cs` | 既存タイムラインで素材直下にキー/チャンネル展開。フォルダー集約、キー移動、曲線。素材固有キーフレーム・振る舞いノードは別ドックだが配置・時間・選択を共用。 |
| 音楽 | `WorkspaceWindow.Music354.cs`、`WorkspaceWindow.Daw357.cs`、`WorkspaceWindow.Daw362.cs:ProjectTempo362, AlignChords362`、`StudioDawTempo362.cs`、`WorkspaceWindow.DawBus367.cs`、`WorkspaceWindow.AudioEditingR9.cs` | ピアノロール・歌唱、音楽ミキサー、楽器・音源ブラウザー、音楽トランスポート。テンポ・拍子とコードは実際のプロジェクト時間/音楽処理に接続し、表示だけの設定を完成扱いしない。バスやセンド、音量キーと音声処理を共通化。 |
| AI・音声 | `ProductionJobs.cs`、`WorkspaceWindow.UnifiedPoolFix48.cs:BuildAutoLabelSwitchFix48, YieldToForegroundAiFix48`、`WorkspaceWindow.AiCenterR134.cs`、`StudioSpeechProvidersR141ifix14a.cs`、`StudioSpeechDraftR141ifix14c.cs`、`StudioSpeechSessionR141ifix14d.cs`、`WorkspaceWindow.SpeechSinging424.cs` | 生成ジョブ、キャンセル・進捗・エラーと素材登録を共用。記事・台本は音声/会話の動線に統合。自動ラベルは前景処理に譲る。モデル導入と寿命管理を個別GUIに重複実装しない。 |
| 配信・出力 | `WorkspaceWindow.InputDockR141g1.cs`、`WorkspaceWindow.LoopLanesR141f2b.cs`、`WorkspaceWindow.OutputFix50.cs`、`StudioNativeExport388.cs` | 入力ソース・ループ・配信・出力は共通タイムラインの評価結果を利用。通常編集とは別のプロジェクトを作らない。デバイス対応はアダプターで実証。 |

## 00.154 の実変更
1. `main.dart`: テンポ・コード表示準備ボタンを削除。既存のプロファイルフィールドは互換性のため残す。テンポ/コード実装時に実際の編集機能を移植する。
2. `tree` は必ず対象フォルダーと編集先用途を受け取る。呼び出し元が存在しない全体ツリー用分岐、常時無効の通常フォルダー作成ボタン、種類別フォルダー作成ボタン、全体ツリー専用のルート復帰操作を削除。通常の新規フォルダーは既存タイムライン/プールで作成でき、タイムラインの親へ戻る経路を維持。
3. `folderMatches(node,kind)` を `isFolderNode(node)` に置換。種類判定の意味が消えた引数、定数を返す folderLabel、種類別の新規フォルダー作成引数・後処理を撤去。画像、3D、階層管理が同じフォルダー選択ダイアログを使用し、選択中の改訂変化・削除済み対象を拒否する。子作成と配置ボタンの親ロック判定を追加。
4. 既存保存形式、Core ABI、`folder_kind` の読み書き、既存配置プロファイルは互換性優先で維持。各種フォルダー素材の登録/再配置、親レーンの合成順位は 00.153 の実装を維持。

## 確認できた未解決差分（今回の修正ではない）
- Next `dock_identity.dart` のプレイビュー2～8・タイムライン2という固定スロットは汎用インスタンス管理ではない。旧版の単一ドック選択/前面化や外部ドックのインスタンス契約に照らして整理が必要。数をさらに増やすことは移植の達成条件ではない。既存配置を壊すため今回は消さない。
- `workspace_contract.dart` の14標準ドックは旧版の全ドックを移植済みという意味ではない。独立した画像/3D/2D/音楽ドック、AI等は実機能を移植してから登録。`3Dフォルダー確認`、`シーンコレクション`、`ドック転送` と旧版の役割・配置との対応も再精査する。外部JSON登録の動線は機能を削除しない。
- 旧版ではキー行が対象クリップの直下に展開される。Next は選択チャンネルを末尾に表示する方式が残る。キー移動・曲線・素材固有アクション/ノードは未移植。
- 旧版 `StudioHierarchyFix58.WorldPose` と `LocalPose` / 拘束を Next の `preview::plan` が全面的に再現していない。描画順だけで完了としない。フォルダー単位の変形・関節拘束の移植が必要。
- 旧版移行は `Core/avs_core/src/legacy.rs` の限定的な読み取り専用移行を超えていない。旧データの全属性が編集できるとは言えない。
- 上部ツールバーの横スクロール/折返し、ドック内の重複操作や編集ウィンドウ、テンポ・コード、生成・配信の全機能は継続監査対象。今回の静的検査では実際のGUIの配置や実機動作を保証しない。

## 移植の受入条件
新規変更には対象となる旧版のファイル/関数、利用者による明示変更、変更前後の操作、共通Core接続、旧保存データ互換性、不要になった旧入口、実行可能な回帰テストを記録する。既存の独立ドック・機能を勝手に統合しない。旧版の根拠がない新規仕様を移植と称しない。未実装のボタン・ダミー・架空の検証結果を通常UIに追加しない。実コンパイル・実機試験・静的検査を区別し、旧版との同等性を確認するまでは完成としない。

## 参照元ハッシュ照合
以下の主要参照ファイルは旧版マニフェストとSHA-256が一致。記載外のファイルは関連移植時に再確認する。
- `Program.cs`: `9679452fb91fcbb52f46c0c1dc82665bc8bb5ee6ec1e925ac44aed0afc57165e`
- `WorkspaceWindow.NavigationFix101.cs`: `582f1e976ccf0f75965f230bc87480588d420761db208733be717b45ee976c92`
- `ProductionDockCatalog.cs`: `a902138cd86be81cb5687855f67c4a3741c28aff3e899f439edf93593e017f57`
- `DockTransferRules.cs`: `85694003a7c1af3f4c6c69733d58325b8bb1749d7849b22349c6d7f1d100f19a`
- `WorkspaceWindow.UnifiedPoolFix48.cs`: `1e1d4e2c0116f769921688f00f3779bed032b87e1317d3b441c682f54c1aa5db`
- `WorkspaceWindow.Creative348.cs`: `58ad680eeed1d88e25bc2ad22daa900d273be79f31e1c6d10e32478380476601`
- `StudioHierarchyFix58.cs`: `165925cf3ecbc75b40f0ed35a716b6bf908280f3ed2cc8e4396513aa503d4a81`
- `WorkspaceWindow.FolderTimelineFix59.cs`: `3e1468b100b04045580a2afab8aed9fe443d54c4922a869b19297a2016157bf1`
- `WorkspaceWindow.HierarchyFix58.cs`: `1d83fbec06a39c3a55b90555a7fe6128d61b7e6fe6d9a615ad08a03bcf42cc70`
- `WorkspaceWindow.Raster349.cs`: `1ba0310e308adcea1f5286e0e63a99026ea85728fb0cdee358b1467042dd88bf`
- `WorkspaceWindow.PuppetModeling351.cs`: `96a14d25438ed52d8bf6357f5eb2f57745360b0b0703f5f84374871f3ca43675`
- `WorkspaceWindow.ModelingFix54.cs`: `8df12c668be47f3ee51a874f8339c1188e537055014e83e5cff51698a24e2b68`
- `WorkspaceWindow.KeyChannelsFix73.cs`: `16232b98d0d9ca1ddeef190574a117d64cca77d9d073e889e35e09adc815a7f3`
- `WorkspaceWindow.KeyMoveFix74.cs`: `ccae1437869b61c616cfcc88173e4d7a22ea8791fd93180cad7b40dc647ea551`
- `WorkspaceWindow.KeyCurvesFix75.cs`: `ade9db82e1d373fbafea79235c945fc6b5311ce5790ce0e5690c9f7342bdaf89`
- `WorkspaceWindow.Music354.cs`: `19fb51903b293c64c48cd63766592bb4650d12e1105228aeedd3492032025c60`
- `WorkspaceWindow.Daw357.cs`: `b46fd36a2374b6f6556305fc590a92752b1815e0de35fcda4a0a5cf4f37413ca`
- `WorkspaceWindow.Daw362.cs`: `741659929610f3a22019b335138b166ba013b3a23341c71aca9d3fdfcc98352d`
- `ProductionJobs.cs`: `b15ceadf9c9caac26129f7c1fa4d54c1c4ce468ff343e612c66e6722b49802d0`
- `WorkspaceWindow.InputDockR141g1.cs`: `5fae70dfa35033cb2e255de3b0c52072f61f0ca5f3688b75fcac623ece3a5ba2`
- `WorkspaceWindow.OutputFix50.cs`: `49798ff7b11d4e020c7b73ec2806556e768951b97cae7b32ea64a5c6957103fd`
