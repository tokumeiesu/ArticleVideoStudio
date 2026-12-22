# AVS Next 00.234 — DAW集中移植 第39回

基底: Next00.233-DawBusPdcDockClose。Universal Manager 3.57用exact-base ZIP。

- 共通のDockTreeViewは表示可能なviewport内で分割する。最低高さを合計してworkspaceを画面外へ伸ばす処理と、外側ScrollView/ensureVisibleを廃止。収まらない分割はタブ群へまとめ、ドックIDを保持し、追加・指定されたドックを選択する。自動適応のみでは保存ツリーを書き換えない。適応状態で明示的なタブ選択/移動/分割変更をすると表示ツリーが保存される。内部リストのスクロールは保持。
- WideDockToolbarとisWideDockを共通基準として追加。音楽トランスポート、タイムライン、タイムライン2で利用。固定・フローティング共通のヘッダーのドック名付近がドラッグハンドル、中央の操作領域が独立、右端は閉じるボタン。狭い場合は操作を「その他の操作」へ移す。互換グリッドでは横長ドックを全幅行として配置。自由分割の手動配置は維持。旧workspace_layout.dartは未使用の互換テスト用クラスであり本番の表示経路には存在しない。
- ワークスペース追加ボタンをタブ列の末尾へ。小画面のピッカーでも右側。通常時のステータスとエラー表示を最下段の固定26pxに統合し、長文は詳細ダイアログで閲覧。画像報告のinvalid node/time/id自体は別件で、エラー文の発生条件は未確認。
- Avalonia StudioNativeInstrument389.csの既存補正、Next00.232のDawTimelineInstrumentStreamを譜面試聴へ再利用。旧CLAP399ワーカー、PCMストリーミング、明示承認、排他デバイスリースを維持。鍵盤の予測不能な実入力は因果的に処理し、固定遅延0〜48000サンプルを受理する。楽器の固有遅延＋デバイス/バッファ遅延は残る。ゼロ遅延化ではない。譜面試聴のみ既知入力を先読みして報告遅延を取り除く。
- 全5OS同一のGUIファイルを使用。OS固有コード・ABI・依存関係の追加なし。外部プラグイン実行は既存のWindows/Linux/macOSアダプターの範囲、Android/iOSのネイティブホストは未完成。

検証: 実CLAP試験とSDK不要の5OSステージング、Manager exact-base適用を区別。Flutter/Dart/Rust SDKがないためGUIテストの実行・実コンパイル・実機検証は未実施。新しいFlutterテストはTools/build.pyの既存テスト経路で実行可能。
