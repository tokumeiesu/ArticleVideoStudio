# Next00.105 — OutlinerBuildRepair

- ユーザーの Windows cargo test ログ (00.103): mesh_convex_bevel.rs:37 `<-1e-8` を `< -1e-8` に修正。Rust ソース全体を同種の負数比較について静的に検査。gpu.rs の image::io::Limits 2箇所を image::Limits に更新。00.104 のループ実装を維持。
- Blender Outliner の公式 Usage（検索取得本文、ページ直接取得は不可）: https://docs.blender.org/manual/en/5.0/editors/outliner/usage.html 。公式マニュアルの旧版画像（階層・アイコン・目）: https://docs.blender.org/manual/fr/2.90/_images/editors_outliner_example.png 。CGWORLD 操作記事・画像: https://cgworld.jp/regular/202101-ggblender-05.html 。観察: 開閉・種別・名前・表示の列構成、コレクションへドラッグで移動。
- OBS Sources Guide: https://obsproject.com/kb/Sources-Guide 。公式説明と OBS 画面画像を参照。表示・順序・追加とプレビュー連携が基準。今回は既存階層の表示切替を改善するのみ。実キャプチャ、配信、OBS ソース順の完全移植は未着手。
- Google Material 3 Expressive: https://design.google/library/expressive-material-design-google-research 。選択とドロップ先の色、角丸、短い状態遷移、モーション軽減を共通テーマに接続。公式モーションシステムの完全実装ではない。
- 素材プール・階層・シーンコレクションに共通の行UI。素材種別アイコン、▽、目、選択色、ロック表示、ドラッグハンドル。狭幅は余白/インデントを制限し、ドラッグハンドルを省略する（既存階層の移動ダイアログを利用）。フォルダーの目は狭幅では既存メニューにも残す。ドラッグはハンドルから開始し、許可されたフォルダーまたはルート/現在のスコープの行へドロップ。親のみ更新、絶対時間・レーン・ID・素材参照と子階層を保持し、共通 Core が選択、Undo/Redo、保存を担当。親の時間範囲を超える移動、循環、ロックされた子孫、旧revision を拒否。フォルダーを自動拡張・時刻変更しない。複数同時移動・Ctrlリンク・兄弟順移動は未実装。
- 実際の Windows のコンパイル成功は未確認。Rust / Flutter SDK 不在の環境につき、追加 Rust / Flutter テストは未実行。静的検査、独立参照試験、Manager 更新検証と区別する。
