# Next00.111 — ExpressiveFloatingDocks

ユーザー添付 170–175.png（旧版・編集/切離し/3D/再ドッキング/画像編集/DAW）を参照。Foundation `Common/Program.cs` の FloatPaneAtV12355 / RestoreFloatingV12355、`WorkspaceWindow.InteractionR14.cs` の DetachDockR14、`StudioDockRecoveryR95.cs` を確認。座標は画面物理ピクセルでなくワークスペース論理ピクセル、浮動中も同一の素材/選択/編集 Core、前後順、余白を消費しないリサイズグリップ、無効な復帰先ではカードを残すという契約を移植する。

- 現在登録済み14ドック全てに共通切離しボタンと同一カード描画を適用。Stack上の独立カードをタイトルドラッグで移動、左右辺・下辺・下角でサイズ変更、クリック/タッチで最前面に。長押しハンドルで既存分割ツリー四辺/中央に再ドッキング。またメニューでも移動先指定。分割ツリーから除いた同一IDのカードのみ表示し、元のプロジェクトとRust Coreは共通。GlobalKeyによる同フレーム再親子化を採用（実機未検証）。
- ワークスペース別の浮動矩形とZ順を明示的な配置保存/復元に含め、schema 3、旧1/2を読む。復帰先の検証、浮動/分割重複禁止、領域縮小時にカード全体を収める。切離し時は自由分割へ切替。戻す既定は末尾のドックの下、旧版の元スロット完全復元は未移植。現在のグリッド設定は維持。別OSネイティブウィンドウへの切離しは対象外。
- 外観: Material 3 Expressive公式の形状・色・タイポグラフィ・動きの方針を参考に、16/24dp角丸、色役割、3dpアクセント、浮動カードの前面/背面トーン・影、ヘッダー色/形状遷移、スプリング近似の出現を共通適用。ポインター移動中の座標は即時更新、OSモーション軽減時は時間ゼロ。Google公式スプリング定数ではなくAVS調整値。全コンポーネントの正式適合・実画面・アクセシビリティ評価は未完。
- 公式参考: https://developer.android.com/develop/ui/compose/designsystems/material3 、https://m3.material.io/ 、https://api.flutter.dev/flutter/widgets/MediaQueryData/disableAnimations.html 、https://api.flutter.dev/flutter/widgets/Draggable-class.html 。
- 未完成: 旧版全ドックの移植、各エディターのモーダルをドックへ分割、画面ごとの標準構成・ツール群、カメラ/配信送信、ネイティブウィンドウ、ドラッグ直接切離し・浮動中の元スロット自動復帰、実機検証。Foundation/Manager/Rust Core/YouTube 00.110の機能は変更しない。
