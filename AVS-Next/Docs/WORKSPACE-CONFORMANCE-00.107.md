# Next00.107 — Undo ID整合性と登録フォルダー検索
- ユーザーの00.105 Windows実測: Rust/FFIコンパイル成功、114テスト中110成功、1失敗、3 GPU試験ignored。00.106更新適用成功、00.106ビルド未報告。
- 失敗したフォルダー複製テストはUndo後のnext_id=9を6と比較していた。既存EngineのID high-water markを維持し、全Project内容の比較（next_idのみ明示的に調整）、Redo、Undo後の新規分岐で廃棄ID非再利用、Redo破棄、保存ロードの試験を追加。実装の安全性を弱めない。
- 登録フォルダー名の変更はrevision検査・UTF-8 512バイト上限・空名拒否、共通Undo/Redo。元フォルダー・既存配置・スナップショット内部は変更しない。検索は登録名、子要素名、素材名の部分一致（大文字小文字非区別、複数語AND）、名前順、IDで同名を安定化。通常の素材一覧/階層は検索対象外。カタログ分類、サムネイルは未実装。
- 参考: https://docs.blender.org/manual/en/3.6/editors/asset_browser.html と https://m3.material.io/components/menus/guidelines 。既存M3共通テーマ使用。完全Expressive認定なし。
- 5OS共通Core/GUI、Foundation・Manager・署名・SDK変更なし。Rust/Flutter SDKのない作業環境で実コンパイル不可。
