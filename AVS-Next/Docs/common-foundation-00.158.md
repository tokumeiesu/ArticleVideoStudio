# 00.158 — 共通基盤集中改修 1/3

正規基底: Next00.157。旧版参照: Foundation05.39-MobileCompilerHotfix / Source/Common/DockTransferRules.cs (DockTransferRules, DockRegistry532, ExternalDock535)、WorkspaceWindow.FolderTransformsFix60.cs、StudioGroupTransformR80.cs。旧版を正規仕様とし、ワークスペースを機能の許可境界にしない。既存操作、保存形式、Core ABI、標準ドックの種類を変えない。

- ProjectSession が素材選択を所有する。配置選択は引き続きRustが正本。失敗したコマンドで状態を更新しない。プロジェクト交換で素材選択を解除する。
- ProjectEdits が単一の編集用セッションへの操作、再生との調停、確定通知とエラーを担当。初期 state を除き、外部ドック登録も共通窓口を経由する。変形確定コマンドを共通化。親子変形行列そのものの移植は未完了。
- ProjectTransfer が既存のドラッグ、階層移動、フォルダー登録、レーンへの配置の入力検証とコマンド作成を担当。素材種類で制限しない。Rustが最終検証・トランザクションを担当。新しいドロップ操作を追加していない。
- DockHost が既存登録情報から描画ファクトリーを選ぶ。全DockRoleのファクトリーが存在することを初期化時に検証。旧配置IDを変更しない。既存GUIはまだ一部main.dartにある。新規ドックの移植時は独立Widgetを登録する。
- ProductionJobs を通知可能にし、実処理の状態を購読できるようにした。既存の中止契約は維持。AI等の未移植処理の接続は今回対象外。

## 残る基盤の合格条件（個別ドック機能の完成率と区別する）
第2回: 親子変形・アニメーション評価と変形確定の整合性、共通フォルダーフォーカス、ドック配置ID管理、OSアダプター責任境界の整理。
第3回: 全体接続・旧版保存互換性の検査、移植用の登録手順、回帰テスト実行経路・実機確認項目の整備、残存する重複の除去。SDKや実機が利用できない項目は明示し、合格と偽らない。

今回の新規試験: foundation_gateways_test.dart (5件)。Flutter SDKがないため未実行。
